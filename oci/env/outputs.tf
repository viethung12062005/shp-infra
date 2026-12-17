output "instance_id" {
  description = "VM that runs SHP."
  value       = local.instance_id
}

output "public_ip" {
  description = "Public IP of the new VM; null in reuse mode."
  value       = local.create_vm ? oci_core_instance.shp[0].public_ip : null
}

output "nsg_id" {
  description = "SHP network security group."
  value       = oci_core_network_security_group.shp.id
}

output "reuse_nsg_attach_command" {
  description = "Reuse mode only: run once, after review, to add the SHP NSG to the primary VNIC. It keeps the NSGs already there."
  value = local.reuse ? format(
    "oci network vnic update --vnic-id %s --nsg-ids '%s' --force",
    local.primary_vnic.id,
    jsonencode(distinct(concat(tolist(local.primary_vnic.nsg_ids), [oci_core_network_security_group.shp.id]))),
  ) : null
}

output "buckets" {
  description = "Bucket names by purpose."
  value = merge(
    { for k, b in oci_objectstorage_bucket.data : k => b.name },
    { audit = oci_objectstorage_bucket.audit.name },
  )
}

output "vault_id" {
  description = "Vault that holds the SHP secrets."
  value       = oci_kms_vault.shp.id
}

output "key_id" {
  description = "Master encryption key for the secrets."
  value       = oci_kms_key.shp.id
}

output "dkim_cname" {
  description = "CNAME record to add to the DNS of email_domain."
  value = {
    name  = oci_email_dkim.shp.dns_subdomain_name
    value = oci_email_dkim.shp.cname_record_value
  }
}
