# Offline: the provider is mocked, nothing reaches OCI.
mock_provider "oci" {}

variables {
  region              = "ap-singapore-1"
  tenancy_ocid        = "ocid1.tenancy.test"
  operator_group_name = "shp-operators"
  budget_alert_email  = "alerts@example.com"
}

run "foundation" {
  command = apply

  assert {
    condition     = oci_objectstorage_bucket.terraform_state.access_type == "NoPublicAccess" && oci_objectstorage_bucket.terraform_state.versioning == "Enabled"
    error_message = "The state bucket must be private and versioned."
  }

  assert {
    condition     = oci_budget_alert_rule.any_charge.threshold_type == "ABSOLUTE" && oci_budget_alert_rule.any_charge.threshold == 0.01 && oci_budget_alert_rule.any_charge.type == "ACTUAL"
    error_message = "The budget must alert on any actual charge."
  }

  assert {
    condition     = contains(oci_budget_budget.shp.targets, var.tenancy_ocid)
    error_message = "The budget must cover the whole tenancy."
  }

  assert {
    condition     = alltrue([for s in oci_identity_policy.shp.statements : strcontains(s, "in compartment id ${oci_identity_compartment.shp.id}") && !strcontains(s, "all-resources")])
    error_message = "Every policy statement must be limited to the SHP compartment and name a resource family."
  }
}

run "bad_email_is_refused" {
  command = plan

  variables {
    budget_alert_email = "nobody"
  }

  expect_failures = [var.budget_alert_email]
}
