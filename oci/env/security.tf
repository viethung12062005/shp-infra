resource "oci_kms_vault" "shp" {
  compartment_id = var.compartment_ocid
  display_name   = "shp-vault"
  vault_type     = "DEFAULT"
  freeform_tags  = local.tags
}

# Software-protected keys are free of charge.
resource "oci_kms_key" "shp" {
  compartment_id      = var.compartment_ocid
  display_name        = "shp-master-key"
  management_endpoint = oci_kms_vault.shp.management_endpoint
  protection_mode     = "SOFTWARE"
  freeform_tags       = local.tags

  key_shape {
    algorithm = "AES"
    length    = 32
  }
}

resource "oci_identity_dynamic_group" "shp" {
  compartment_id = var.tenancy_ocid
  name           = "shp-vm"
  description    = "SHP VM instance principal"
  matching_rule  = "instance.id = '${local.instance_id}'"
  freeform_tags  = local.tags
}

locals {
  subject          = "Allow dynamic-group ${oci_identity_dynamic_group.shp.name}"
  scope            = "in compartment id ${var.compartment_ocid}"
  writable_buckets = join(", ", [for b in oci_objectstorage_bucket.data : "target.bucket.name='${b.name}'"])
}

resource "oci_identity_policy" "shp" {
  compartment_id = var.compartment_ocid
  name           = "shp-vm-policy"
  description    = "SHP VM: read its secrets, use its key and buckets; audit is append and read only"
  freeform_tags  = local.tags

  statements = [
    "${local.subject} to read vaults ${local.scope} where target.vault.id = '${oci_kms_vault.shp.id}'",
    "${local.subject} to read secret-family ${local.scope} where target.vault.id = '${oci_kms_vault.shp.id}'",
    "${local.subject} to use keys ${local.scope} where target.key.id = '${oci_kms_key.shp.id}'",
    "${local.subject} to read buckets ${local.scope}",
    "${local.subject} to manage objects ${local.scope} where any {${local.writable_buckets}}",
    "${local.subject} to manage objects ${local.scope} where all {target.bucket.name='${oci_objectstorage_bucket.audit.name}', any {request.permission='OBJECT_CREATE', request.permission='OBJECT_INSPECT', request.permission='OBJECT_READ'}}",
  ]
}
