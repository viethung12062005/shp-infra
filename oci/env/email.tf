# OCI Email Delivery. SMTP credentials are created by hand (they would otherwise be stored in state).
resource "oci_email_email_domain" "shp" {
  compartment_id = var.compartment_ocid
  name           = var.email_domain
  freeform_tags  = local.tags
}

resource "oci_email_dkim" "shp" {
  email_domain_id = oci_email_email_domain.shp.id
  name            = var.dkim_selector
  freeform_tags   = local.tags
}

resource "oci_email_sender" "shp" {
  for_each       = var.email_senders
  compartment_id = var.compartment_ocid
  email_address  = "${each.key}@${var.email_domain}"
  freeform_tags  = local.tags
}
