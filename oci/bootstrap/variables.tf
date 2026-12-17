variable "region" {
  description = "Home region of the tenancy (IAM and budgets are only writable there)."
  type        = string
}

variable "tenancy_ocid" {
  description = "Tenancy OCID; parent of the SHP compartment and target of the budget."
  type        = string
}

variable "compartment_name" {
  description = "Name of the compartment that holds every SHP resource."
  type        = string
  default     = "shp"
}

variable "operator_group_name" {
  description = "Existing IAM group of the people who apply oci/env. Terraform does not create users or groups."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9._-]+$", var.operator_group_name))
    error_message = "operator_group_name must be a plain group name (letters, digits, dot, underscore, hyphen)."
  }
}

variable "budget_alert_email" {
  description = "Recipient of budget alerts. Supply at apply time; never commit a real address."
  type        = string

  validation {
    condition     = can(regex("^[^@ ]+@[^@ ]+$", var.budget_alert_email))
    error_message = "budget_alert_email must be an email address."
  }
}

variable "budget_amount" {
  description = "Monthly budget in the tenancy currency. The alert fires on any charge, not at this amount."
  type        = number
  default     = 1

  validation {
    condition     = var.budget_amount >= 1
    error_message = "budget_amount must be at least 1."
  }
}
