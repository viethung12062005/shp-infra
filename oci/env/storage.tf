data "oci_objectstorage_namespace" "this" {
  compartment_id = var.compartment_ocid
}

resource "oci_objectstorage_bucket" "data" {
  for_each       = toset(["documents", "quarantine", "kb", "ocr", "backups"])
  compartment_id = var.compartment_ocid
  namespace      = data.oci_objectstorage_namespace.this.namespace
  name           = "${var.bucket_prefix}-${each.key}"
  access_type    = "NoPublicAccess"
  versioning     = "Enabled"
  freeform_tags  = local.tags
}

# Separate resource: OCI does not allow retention rules on a versioned bucket.
resource "oci_objectstorage_bucket" "audit" {
  compartment_id = var.compartment_ocid
  namespace      = data.oci_objectstorage_namespace.this.namespace
  name           = "${var.bucket_prefix}-audit"
  access_type    = "NoPublicAccess"
  versioning     = "Disabled"
  freeform_tags  = local.tags

  retention_rules {
    display_name     = "shp-audit-worm"
    time_rule_locked = var.audit_retention_lock_time

    duration {
      time_amount = var.audit_retention_days
      time_unit   = "DAYS"
    }
  }
}

# Needs the service statement created by oci/bootstrap.
resource "oci_objectstorage_object_lifecycle_policy" "backups" {
  namespace = data.oci_objectstorage_namespace.this.namespace
  bucket    = oci_objectstorage_bucket.data["backups"].name

  dynamic "rules" {
    for_each = toset(["objects", "previous-object-versions"])
    content {
      name        = "shp-expire-${rules.key}"
      action      = "DELETE"
      is_enabled  = true
      time_amount = var.backup_retention_days
      time_unit   = "DAYS"
      target      = rules.key
    }
  }
}
