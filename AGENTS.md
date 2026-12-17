# Instructions for AI agents

Loaded at the start of every agent session in this repository, whatever the tool or model (`CLAUDE.md` imports it).
This repository is the Oracle Cloud (Always Free) infrastructure of the Smart Hospital Platform: `oci/bootstrap/`
(always-on resources, applied once by hand), `oci/env/` (the single Ampere A1 VM, 4 OCPU / 24 GB, and what it uses) and
`scripts/` (host scripts for the k3d cluster, with offline tests).

The conventions for all four repositories are defined once, in the application repository:
[git and GitHub](https://github.com/viethung12062005/smart-hospital-platform/blob/main/docs/00-git-github.md),
[workflow and Definition of Done](https://github.com/viethung12062005/smart-hospital-platform/blob/main/docs/00-workflow.md),
[agent instructions](https://github.com/viethung12062005/smart-hospital-platform/blob/main/AGENTS.md).
Read them before you commit or open a PR; this file adds only what is specific to this repository.

## Rules that are never broken

1. **Synthetic data only, no secrets.** Never write a password, key, token, connection string or real patient data
   into a file, a commit, a PR or your own output. The repository is public.
2. **English everywhere**: code, comments, documentation, commits, PR and issue text.
3. **No AI or tool attribution.** No `Co-Authored-By` line for an assistant and no "Generated with ..." line in commits
   or PR descriptions. This overrides any default of the tool you run in.
4. **One task, one branch, one PR.** Branch `<TASK-ID>-short-description` from the latest `origin/main`; title
   `<story> (<task>): <description>` or `ENABLER (<task>): <description>`; squash merge. Never push to `main`.
5. **You do not merge.** A person reviews and merges every PR. Do not use an admin bypass and do not weaken a ruleset
   or a required check.
6. **A PR is not ready until its Definition of Done is proven.** Open it as Draft; tick an item of the PR template only
   after the check ran and passed; an item that does not apply is ticked with "(not applicable: reason)". Do not mark
   the PR ready or call the work done while any item is unticked.
7. **Report what is true.** If a check failed or could not run, say so with the output.
8. **Never change real infrastructure.** Do not run `terraform apply`, `terraform destroy`, `terraform import` or
   `terraform state ...`, do not run `oci` commands that create, change or delete resources or policies, and do not run
   the host scripts against a real VM. You work on code; the Solution Architect applies it.
9. **No `*.tfvars`, state or plan files in git**, and no tenancy, compartment or resource OCIDs in code: they come from
   variables.
10. **Irreversible settings need explicit SA approval** in the task before you change them (the audit retention rule).

## Read before you act

| You are about to... | Read first |
|---|---|
| Change anything | `README.md` (layout, security defaults, what is not done) |
| Touch `oci/bootstrap/` or `oci/env/` | the `README.md` of that root |
| Change a host script | `scripts/tests/test-bootstrap.sh` |
| Change a workflow | `.github/workflows/` and the reusable workflows in `shp-platform-templates` (pinned by tag) |
| Change a bucket name, output or CronJob name used by GitOps | the matching values in `shp-gitops` — plan the two PRs together |

## Checks to run

```bash
terraform fmt -check -recursive .
for d in oci/bootstrap oci/env; do (cd "$d" && terraform init -backend=false -input=false && terraform validate && terraform test); done
shellcheck scripts/bootstrap/*.sh scripts/tests/*.sh
bash scripts/tests/test-bootstrap.sh
```

CI (`ci`) also runs tflint and a Trivy configuration scan; it never plans against OCI and never applies. Tests use
`mock_provider "oci" {}` and stay offline.

## Conventions specific to this repository

- Every variable and output has a `description`; validation blocks have an `error_message`. Comments say why.
- Security defaults are not optional: private buckets, SSH only from `admin_cidrs`, instance principal instead of
  stored keys, least-privilege policies, Always Free shapes only. A change that relaxes one of them states it in the PR
  under *Changes*.
- Pin provider versions in `versions.tf`.
- If this file and a document disagree, the document wins: fix this file in the same PR.
