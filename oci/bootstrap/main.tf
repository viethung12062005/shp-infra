locals {
  tags = { project = "shp" }

  # Resource families oci/env needs, all limited to the SHP compartment.
  operator_families = [
    "instance-family",
    "virtual-network-family",
    "volume-family",
    "object-family",
    "vaults",
    "keys",
    "secret-family",
    "email-family",
    "policies",
  ]
}

data "oci_objectstorage_namespace" "this" {
  compartment_id = var.tenancy_ocid
}

resource "oci_identity_compartment" "shp" {
  compartment_id = var.tenancy_ocid
  name           = var.compartment_name
  description    = "Smart Hospital Platform (synthetic data only)"
  freeform_tags  = local.tags
}

resource "oci_identity_policy" "shp" {
  compartment_id = oci_identity_compartment.shp.id
  name           = "shp-operators"
  description    = "Least privilege for SHP operators and for Object Storage lifecycle rules"
  freeform_tags  = local.tags

  statements = concat(
    [for family in local.operator_families : "Allow group ${var.operator_group_name} to manage ${family} in compartment id ${oci_identity_compartment.shp.id}"],
    # Without this the Object Storage service cannot run the lifecycle rule that expires old backups.
    ["Allow service objectstorage-${var.region} to manage object-family in compartment id ${oci_identity_compartment.shp.id}"],
  )
}

# The target is the root compartment, so a charge anywhere in the tenancy is caught.
resource "oci_budget_budget" "shp" {
  compartment_id = var.tenancy_ocid
  display_name   = "shp-budget"
  amount         = var.budget_amount
  reset_period   = "MONTHLY"
  target_type    = "COMPARTMENT"
  targets        = [var.tenancy_ocid]
  freeform_tags  = local.tags
}

# Everything SHP uses is Always Free, so any charge at all is a mistake.
resource "oci_budget_alert_rule" "any_charge" {
  budget_id      = oci_budget_budget.shp.id
  display_name   = "shp-any-charge"
  type           = "ACTUAL"
  threshold      = 0.01
  threshold_type = "ABSOLUTE"
  recipients     = var.budget_alert_email
  message        = "SHP tenancy has a charge above 0. Everything should be Always Free."
}

resource "oci_objectstorage_bucket" "terraform_state" {
  compartment_id = oci_identity_compartment.shp.id
  namespace      = data.oci_objectstorage_namespace.this.namespace
  name           = "shp-tfstate"
  access_type    = "NoPublicAccess"
  versioning     = "Enabled"
  freeform_tags  = local.tags
}
