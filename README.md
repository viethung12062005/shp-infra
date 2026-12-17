# shp-infra

Infrastructure for the Smart Hospital Platform on **Oracle Cloud Always Free**: one Ampere A1 VM (4 OCPU, 24 GB) that
runs a single-node k3d cluster. What runs inside the cluster is defined in `shp-gitops` and applied by Argo CD.
Synthetic data only.

```
oci/bootstrap/     compartment, operator policy, budget alert, state bucket      (applied ONCE by hand)
oci/env/           VM or reused VM, NSG, buckets, Vault and key, instance principal, Email Delivery
scripts/bootstrap/ host scripts: install-k3d.sh, shp-up.sh, shp-down.sh, uninstall-k3d.sh, k3d-shp.yaml
scripts/tests/     offline tests of the host scripts (every external tool is a stub)
.github/workflows  ci · pr-title
```

## Process
1. Apply `oci/bootstrap` once (see its README).
2. Apply `oci/env` (see its README). A new VM installs k3d through cloud-init.
3. Install Argo CD and hand the cluster to `shp-gitops`.
4. `shp-down.sh` backs up and stops the cluster when the VM is needed for something else; `shp-up.sh` starts it again.

Every change goes through a PR. CI never holds cloud credentials, never plans against OCI and never applies; the
Solution Architect applies.

## Security defaults
- No secrets, keys or OCIDs in the repository; they come from variables and OCI Vault.
- Public ingress is 80 and 443 only; SSH only from `admin_cidrs`, never a `/0`.
- Every bucket is private. The audit bucket has a locked retention rule.
- The VM signs in with its instance principal, limited to its own vault, key and buckets; on the audit bucket it can
  create and read, not overwrite or delete. Legacy instance metadata endpoints are off on a new VM.
- The budget alerts on any actual charge.

## Offline checks
```bash
terraform fmt -check -recursive .
for d in oci/bootstrap oci/env; do (cd "$d" && terraform init -backend=false -input=false && terraform validate && terraform test); done
tflint --recursive
trivy config --severity HIGH,CRITICAL --exit-code 1 .
shellcheck scripts/bootstrap/*.sh scripts/tests/*.sh
bash scripts/tests/test-bootstrap.sh
```
`terraform test` uses a mocked provider, so it needs no OCI account (only the provider download on the first `init`).

## Not done yet
Nothing has been applied to OCI. Argo CD installation is manual (`install-k3d.sh` skips it), the optional data volume is
not formatted or mounted, and SMTP credentials and the backup key are created by hand.
