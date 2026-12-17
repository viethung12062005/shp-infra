# oci/env

The SHP runtime: one Always Free Ampere A1 VM (4 OCPU, 24 GB) that runs k3d, its network security group, five private
buckets, Vault and master key, the instance-principal policy and Email Delivery.

Apply `oci/bootstrap` first. A tenancy administrator applies this root (it creates a dynamic group).

```bash
cp terraform.tfvars.example terraform.tfvars   # fill in; git-ignored
cp backend.tf.example backend.tf               # fill in; git-ignored (without it the state is local)
terraform init
terraform plan -out=tfplan                     # read it
terraform apply tfplan
```

## Read before the first apply
- **The audit retention rule is irreversible** after `audit_retention_lock_time`: objects cannot be changed or deleted
  for `audit_retention_days` (default 365), the duration can only grow and the bucket cannot be removed while it holds
  objects under retention.
- **SSH** is open only to `admin_cidrs`. With an empty list no SSH rule exists.

## Reusing an existing VM
Set `existing_instance_id`. Terraform reads the VM, its primary VNIC and subnet, and creates the NSG in that VCN. It
does not manage the VM, so it does not attach the NSG (`oci_core_vnic_attachment` would add a second VNIC). Run the
command from the `reuse_nsg_attach_command` output once, after review; it keeps the NSGs already attached.

Rules add up across NSGs and security lists: if the existing subnet or another NSG already allows SSH from anywhere,
this NSG does not close it. Check that with the owner of those resources. To install the cluster, copy
`scripts/bootstrap/` to the VM and run `install-k3d.sh --plan`, then without `--plan`.

## After apply
1. Email: publish the `dkim_cname` record (and SPF) in the DNS of `email_domain`, then create SMTP credentials for a
   dedicated user and store them as Vault secrets.
2. Backups: create a customer secret key for a user that may only write and list the backups bucket, store it in the
   Vault (`backup-s3-access-key`, `backup-s3-secret-key`) and set the bucket name in `shp-gitops/envs/oci/backups.yaml`.
3. Secret values are never managed by Terraform.

Offline check: `terraform init -backend=false && terraform validate && terraform test`.
