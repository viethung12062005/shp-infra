output "compartment_ocid" {
  description = "Pass to oci/env as compartment_ocid."
  value       = oci_identity_compartment.shp.id
}

output "state_bucket" {
  description = "Bucket for the oci/env state."
  value       = oci_objectstorage_bucket.terraform_state.name
}

output "object_storage_namespace" {
  description = "Object Storage namespace, part of the S3-compatible state endpoint."
  value       = data.oci_objectstorage_namespace.this.namespace
}
