terraform {
  # 1.7 is the first version with mock providers in `terraform test`.
  required_version = ">= 1.7.0"

  required_providers {
    oci = {
      source  = "oracle/oci"
      version = "~> 10.1"
    }
  }
}

# Credentials come from the standard OCI config file or environment of the person who applies.
provider "oci" {
  region = var.region
}
