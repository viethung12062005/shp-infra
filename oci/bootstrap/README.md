# oci/bootstrap

Always-on foundation, applied once by hand by a tenancy administrator: the `shp` compartment, the operator policy, a
budget that alerts on any charge above 0 and the private, versioned state bucket for `oci/env`.

```bash
cp terraform.tfvars.example terraform.tfvars   # fill in; git-ignored
terraform init
terraform plan -out=tfplan                     # read it
terraform apply tfplan
```

- The group in `operator_group_name` must already exist.
- `oci/env` also creates a dynamic group, which lives at tenancy level. The operator policy does not grant that, so
  `oci/env` is applied by a tenancy administrator (or someone granted `manage dynamic-groups`).
- State of this root is local. Keep it somewhere private; never commit it.

Offline check: `terraform init -backend=false && terraform validate && terraform test`.
