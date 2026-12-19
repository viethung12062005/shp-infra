# Offline: the provider is mocked, nothing reaches OCI.
mock_provider "oci" {}

variables {
  region                    = "ap-singapore-1"
  tenancy_ocid              = "ocid1.tenancy.test"
  compartment_ocid          = "ocid1.compartment.test"
  admin_cidrs               = ["203.0.113.10/32"]
  email_domain              = "mail.example.com"
  audit_retention_lock_time = "2030-01-31T00:00:00Z"
  availability_domain       = "AD-1"
  image_id                  = "ocid1.image.test"
  ssh_public_key            = "ssh-ed25519 AAAATEST"
}

run "create_vm" {
  command = apply

  assert {
    condition     = length(oci_core_instance.shp) == 1 && length(oci_core_vcn.shp) == 1 && oci_core_instance.shp[0].shape == "VM.Standard.A1.Flex"
    error_message = "Create mode must build one A1 VM in its own VCN."
  }

  assert {
    condition     = oci_core_instance.shp[0].shape_config[0].ocpus == 4 && oci_core_instance.shp[0].shape_config[0].memory_in_gbs == 24
    error_message = "The default size is 4 OCPU and 24 GB."
  }

  assert {
    condition     = toset(keys(oci_core_network_security_group_security_rule.web)) == toset(["80", "443"]) && toset(keys(oci_core_network_security_group_security_rule.ssh)) == toset(var.admin_cidrs)
    error_message = "Public ingress is 80 and 443; SSH only from admin_cidrs."
  }

  assert {
    condition     = alltrue([for r in oci_core_network_security_group_security_rule.ssh : r.source == "203.0.113.10/32" && r.tcp_options[0].destination_port_range[0].min == 22 && r.tcp_options[0].destination_port_range[0].max == 22])
    error_message = "The SSH rule must open only port 22 to the admin CIDR."
  }

  assert {
    condition     = alltrue([for b in oci_objectstorage_bucket.data : b.access_type == "NoPublicAccess"]) && oci_objectstorage_bucket.audit.access_type == "NoPublicAccess"
    error_message = "Every bucket must be private."
  }

  assert {
    condition     = toset(keys(output.buckets)) == toset(["documents", "quarantine", "kb", "ocr", "backups", "audit"]) && output.buckets["ocr"] == "shp-ocr"
    error_message = "The six buckets (including shp-ocr) must exist."
  }

  assert {
    condition     = one(oci_objectstorage_bucket.audit.retention_rules).time_rule_locked == var.audit_retention_lock_time
    error_message = "The audit retention rule must be locked."
  }

  assert {
    condition     = oci_email_email_domain.shp.name == "mail.example.com" && oci_email_dkim.shp.name == "shp1" && toset([for s in oci_email_sender.shp : s.email_address]) == toset(["no-reply@mail.example.com", "alerts@mail.example.com"])
    error_message = "Email domain, DKIM and both senders must exist."
  }

  assert {
    condition     = output.reuse_nsg_attach_command == null
    error_message = "Create mode attaches the NSG itself."
  }
}

run "reuse_vm" {
  command = apply


  variables {
    existing_instance_id = "ocid1.instance.existing"
  }

  override_data {
    target = data.oci_core_vnic_attachments.existing
    values = {
      vnic_attachments = [{ vnic_id = "ocid1.vnic.primary" }]
    }
  }

  override_data {
    target = data.oci_core_vnic.existing
    values = {
      id         = "ocid1.vnic.primary"
      is_primary = true
      subnet_id  = "ocid1.subnet.existing"
      nsg_ids    = ["ocid1.nsg.foreign"]
    }
  }

  override_data {
    target = data.oci_core_subnet.existing
    values = {
      vcn_id = "ocid1.vcn.existing"
    }
  }

  assert {
    condition     = length(oci_core_instance.shp) == 0 && length(oci_core_vcn.shp) == 0 && length(oci_core_subnet.shp) == 0 && length(oci_core_security_list.shp) == 0
    error_message = "Reuse mode must not create a VM or network."
  }

  assert {
    condition     = oci_core_network_security_group.shp.vcn_id == "ocid1.vcn.existing"
    error_message = "The NSG must be in the VCN of the reused VM."
  }

  assert {
    condition     = strcontains(output.reuse_nsg_attach_command, "--vnic-id ocid1.vnic.primary") && strcontains(output.reuse_nsg_attach_command, "ocid1.nsg.foreign") && strcontains(output.reuse_nsg_attach_command, oci_core_network_security_group.shp.id)
    error_message = "The attach command must target the primary VNIC and keep its NSGs."
  }

  assert {
    condition     = oci_identity_dynamic_group.shp.matching_rule == "instance.id = 'ocid1.instance.existing'"
    error_message = "The dynamic group must match only the reused VM."
  }
}

run "open_ssh_is_refused" {
  command = plan

  variables {
    admin_cidrs = ["0.0.0.0/0"]
  }

  expect_failures = [var.admin_cidrs]
}
