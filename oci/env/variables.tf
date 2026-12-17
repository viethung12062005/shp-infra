variable "region" {
  description = "OCI region."
  type        = string
}

variable "tenancy_ocid" {
  description = "Tenancy OCID (the dynamic group lives at tenancy level)."
  type        = string
}

variable "compartment_ocid" {
  description = "SHP compartment (oci/bootstrap output) that holds every SHP resource."
  type        = string
}

variable "existing_instance_id" {
  description = "OCID of a VM to reuse. Empty creates a new SHP VM. When set, no instance, VNIC, subnet or security list is created, changed or imported."
  type        = string
  default     = ""
}

variable "admin_cidrs" {
  description = "CIDR blocks allowed to reach SSH (22). An empty list opens no SSH."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for c in var.admin_cidrs : can(cidrhost(c, 0)) && !endswith(c, "/0")])
    error_message = "admin_cidrs must hold valid CIDR blocks and never a /0."
  }
}

variable "availability_domain" {
  description = "Availability domain for the VM and block volume (new VM only)."
  type        = string
  default     = null
}

variable "image_id" {
  description = "OCID of an Ubuntu 22.04/24.04 aarch64 platform image (new VM only)."
  type        = string
  default     = null
}

variable "ssh_public_key" {
  description = "SSH public key installed on the new VM (public key only)."
  type        = string
  default     = null
}

variable "ocpus" {
  description = "A1 OCPUs."
  type        = number
  default     = 4

  validation {
    condition     = var.ocpus >= 1 && var.ocpus <= 4
    error_message = "ocpus must be 1 to 4 (Always Free limit)."
  }
}

variable "memory_gb" {
  description = "A1 memory in GB."
  type        = number
  default     = 24

  validation {
    condition     = var.memory_gb >= 6 && var.memory_gb <= 24
    error_message = "memory_gb must be 6 to 24 (Always Free limit)."
  }
}

variable "boot_volume_gb" {
  description = "Boot volume size in GB. OCI volumes cannot shrink."
  type        = number
  default     = 50

  validation {
    condition     = var.boot_volume_gb >= 50 && var.boot_volume_gb <= 200
    error_message = "boot_volume_gb must be 50 to 200."
  }
}

variable "data_volume_gb" {
  description = "Optional extra block volume, attached but not formatted or mounted. 0 creates none."
  type        = number
  default     = 0

  validation {
    condition     = var.data_volume_gb == 0 || (var.data_volume_gb >= 50 && var.data_volume_gb <= 150)
    error_message = "data_volume_gb must be 0 or 50 to 150 (200 GB Always Free in total)."
  }
}

variable "run_bootstrap" {
  description = "Run scripts/bootstrap/install-k3d.sh from cloud-init on the new VM."
  type        = bool
  default     = true
}

variable "bucket_prefix" {
  description = "Prefix of the bucket names; names are unique per Object Storage namespace."
  type        = string
  default     = "shp"
}

variable "backup_retention_days" {
  description = "Days before backup objects and old versions are deleted."
  type        = number
  default     = 35
}

variable "audit_retention_days" {
  description = "Days an audit object cannot be changed or deleted. After the lock time this can only be increased."
  type        = number
  default     = 365

  validation {
    condition     = var.audit_retention_days >= 1
    error_message = "audit_retention_days must be at least 1."
  }
}

variable "audit_retention_lock_time" {
  description = "RFC 3339 time, at least 14 days after the apply, when the audit retention rule locks. IRREVERSIBLE after that time. No default on purpose."
  type        = string

  validation {
    condition     = can(formatdate("YYYY", var.audit_retention_lock_time))
    error_message = "audit_retention_lock_time must be an RFC 3339 time, for example 2030-01-31T00:00:00Z."
  }
}

variable "email_domain" {
  description = "Domain that sends transactional mail and alerts. You must control its DNS."
  type        = string
}

variable "email_senders" {
  description = "Local parts of the approved sender addresses on email_domain."
  type        = set(string)
  default     = ["no-reply", "alerts"]
}

variable "dkim_selector" {
  description = "DKIM selector, unique per email domain."
  type        = string
  default     = "shp1"
}

variable "tags" {
  description = "Extra freeform tags. project=shp is always set."
  type        = map(string)
  default     = {}
}
