# The SHP runtime: one Always Free Ampere A1 VM (or a reused one), its network rules, buckets, vault and email.
locals {
  reuse     = var.existing_instance_id != ""
  create_vm = !local.reuse
  tags      = merge(var.tags, { project = "shp" })

  vcn_id      = local.create_vm ? oci_core_vcn.shp[0].id : data.oci_core_subnet.existing[0].vcn_id
  instance_id = local.reuse ? var.existing_instance_id : oci_core_instance.shp[0].id

  script_dir = "${path.module}/../../scripts/bootstrap"
  cloud_init = join("\n", ["#cloud-config", yamlencode({
    package_update = true
    packages       = ["curl", "ca-certificates", "git", "unattended-upgrades"]
    # install-k3d.sh needs lib.sh and the cluster config next to it.
    write_files = [for f in ["install-k3d.sh", "lib.sh", "k3d-shp.yaml", "shp-up.sh", "shp-down.sh", "uninstall-k3d.sh"] : {
      path        = "/opt/shp/${f}"
      permissions = endswith(f, ".sh") ? "0750" : "0640"
      encoding    = "gz+b64"
      content     = base64gzip(file("${local.script_dir}/${f}"))
    }]
    runcmd = var.run_bootstrap ? [["/opt/shp/install-k3d.sh"]] : []
  })])
}

# ---------------------------------------------------------------- reused VM (read only)

data "oci_core_instance" "existing" {
  count       = local.reuse ? 1 : 0
  instance_id = var.existing_instance_id
}

data "oci_core_vnic_attachments" "existing" {
  count          = local.reuse ? 1 : 0
  compartment_id = data.oci_core_instance.existing[0].compartment_id
  instance_id    = var.existing_instance_id
}

data "oci_core_vnic" "existing" {
  count   = local.reuse ? length(data.oci_core_vnic_attachments.existing[0].vnic_attachments) : 0
  vnic_id = data.oci_core_vnic_attachments.existing[0].vnic_attachments[count.index].vnic_id
}

locals {
  primary_vnic = one([for v in data.oci_core_vnic.existing : v if v.is_primary])
}

data "oci_core_subnet" "existing" {
  count     = local.reuse ? 1 : 0
  subnet_id = local.primary_vnic.subnet_id
}

# ---------------------------------------------------------------- network (own VCN, new VM only)

resource "oci_core_vcn" "shp" {
  count          = local.create_vm ? 1 : 0
  compartment_id = var.compartment_ocid
  display_name   = "shp-vcn"
  cidr_blocks    = ["10.77.0.0/24"]
  dns_label      = "shp"
  freeform_tags  = local.tags
}

resource "oci_core_internet_gateway" "shp" {
  count          = local.create_vm ? 1 : 0
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.shp[0].id
  display_name   = "shp-igw"
  freeform_tags  = local.tags
}

resource "oci_core_route_table" "shp" {
  count          = local.create_vm ? 1 : 0
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.shp[0].id
  display_name   = "shp-rt"
  freeform_tags  = local.tags

  route_rules {
    destination       = "0.0.0.0/0"
    destination_type  = "CIDR_BLOCK"
    network_entity_id = oci_core_internet_gateway.shp[0].id
  }
}

# Empty security list: access is controlled only by the SHP network security group.
resource "oci_core_security_list" "shp" {
  count          = local.create_vm ? 1 : 0
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.shp[0].id
  display_name   = "shp-sl-empty"
  freeform_tags  = local.tags
}

resource "oci_core_subnet" "shp" {
  count                      = local.create_vm ? 1 : 0
  compartment_id             = var.compartment_ocid
  vcn_id                     = oci_core_vcn.shp[0].id
  display_name               = "shp-subnet"
  cidr_block                 = "10.77.0.0/24"
  dns_label                  = "shp"
  route_table_id             = oci_core_route_table.shp[0].id
  security_list_ids          = [oci_core_security_list.shp[0].id]
  prohibit_public_ip_on_vnic = false
  freeform_tags              = local.tags
}

# ---------------------------------------------------------------- network security group (both modes)

resource "oci_core_network_security_group" "shp" {
  compartment_id = var.compartment_ocid
  vcn_id         = local.vcn_id
  display_name   = "shp-nsg"
  freeform_tags  = local.tags
}

resource "oci_core_network_security_group_security_rule" "web" {
  for_each                  = toset(["80", "443"])
  network_security_group_id = oci_core_network_security_group.shp.id
  direction                 = "INGRESS"
  protocol                  = "6"
  source                    = "0.0.0.0/0"
  source_type               = "CIDR_BLOCK"
  description               = "SHP public web ${each.key}"

  tcp_options {
    destination_port_range {
      min = tonumber(each.key)
      max = tonumber(each.key)
    }
  }
}

resource "oci_core_network_security_group_security_rule" "ssh" {
  for_each                  = toset(var.admin_cidrs)
  network_security_group_id = oci_core_network_security_group.shp.id
  direction                 = "INGRESS"
  protocol                  = "6"
  source                    = each.key
  source_type               = "CIDR_BLOCK"
  description               = "SHP admin SSH"

  tcp_options {
    destination_port_range {
      min = 22
      max = 22
    }
  }
}

resource "oci_core_network_security_group_security_rule" "egress" {
  network_security_group_id = oci_core_network_security_group.shp.id
  direction                 = "EGRESS"
  protocol                  = "all"
  destination               = "0.0.0.0/0"
  destination_type          = "CIDR_BLOCK"
  description               = "SHP egress (narrowed per service by NetworkPolicy)"
}

# ---------------------------------------------------------------- VM (new VM only)

resource "oci_core_instance" "shp" {
  count               = local.create_vm ? 1 : 0
  compartment_id      = var.compartment_ocid
  availability_domain = var.availability_domain
  display_name        = "shp-vm"
  shape               = "VM.Standard.A1.Flex"
  freeform_tags       = local.tags

  shape_config {
    ocpus         = var.ocpus
    memory_in_gbs = var.memory_gb
  }

  source_details {
    source_type             = "image"
    source_id               = var.image_id
    boot_volume_size_in_gbs = var.boot_volume_gb
  }

  create_vnic_details {
    subnet_id        = oci_core_subnet.shp[0].id
    assign_public_ip = true
    nsg_ids          = [oci_core_network_security_group.shp.id]
    display_name     = "shp-vnic"
  }

  # IMDSv1 off: instance principal credentials need the v2 header (ADR-0025).
  instance_options {
    are_legacy_imds_endpoints_disabled = true
  }

  metadata = {
    ssh_authorized_keys = var.ssh_public_key
    user_data           = base64encode(local.cloud_init)
  }

  lifecycle {
    ignore_changes = [source_details[0].source_id, metadata["user_data"]]

    precondition {
      condition     = var.availability_domain != null && var.image_id != null && var.ssh_public_key != null
      error_message = "A new VM needs availability_domain, image_id and ssh_public_key; or set existing_instance_id."
    }
  }
}

resource "oci_core_volume" "data" {
  count               = local.create_vm && var.data_volume_gb > 0 ? 1 : 0
  compartment_id      = var.compartment_ocid
  availability_domain = var.availability_domain
  display_name        = "shp-data"
  size_in_gbs         = var.data_volume_gb
  freeform_tags       = local.tags
}

resource "oci_core_volume_attachment" "data" {
  count           = local.create_vm && var.data_volume_gb > 0 ? 1 : 0
  attachment_type = "paravirtualized"
  instance_id     = oci_core_instance.shp[0].id
  volume_id       = oci_core_volume.data[0].id
  display_name    = "shp-data-attachment"
}
