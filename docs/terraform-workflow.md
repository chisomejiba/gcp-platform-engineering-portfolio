# Terraform Workflow

This document describes the plan → review → apply process for infrastructure changes.

## Prerequisites

- Terraform 1.9+
- `gcloud` CLI authenticated: `gcloud auth application-default login`
- Access to the GCS state bucket (requires `roles/storage.objectAdmin` on the bucket)

## Directory Structure

```
terraform/
├── modules/          # Reusable modules (never apply directly)
└── environments/
    ├── dev/          # Apply here for dev changes
    └── prod/         # Apply here for prod changes
```

## Workflow

### 1. Initialize

```bash
cd terraform/environments/prod
terraform init
```

The first `init` downloads providers and configures the GCS remote state backend. Re-run after adding new modules.

### 2. Plan

```bash
terraform plan -out=tfplan
```

Review every change. Flags to watch:

| Symbol | Meaning | Action |
|---|---|---|
| `+` | Resource will be created | Confirm intentional |
| `-` | Resource will be destroyed | High risk — confirm carefully |
| `~` | Resource will be updated in-place | Usually safe |
| `-/+` | Resource will be replaced | Causes downtime — check if avoidable |

**Key questions before applying:**
- Does this plan destroy any resource with `deletion_protection = true`?
- Does a database or cluster replacement appear in the plan?
- Are there any `-/+` changes to stateful resources (Cloud SQL, Memorystore)?

### 3. Review

For infrastructure changes, open a merge request with the plan output attached. At minimum one other person reviews before applying to prod.

```bash
# Save plan output for the MR
terraform show -no-color tfplan > plan-output.txt
```

### 4. Apply

```bash
# Apply the saved plan (not a fresh plan — prevents drift between review and apply)
terraform apply tfplan
```

Apply prod changes during low-traffic windows (early morning or weekends).

### 5. Verify

After apply:

```bash
# Check GKE cluster is still healthy
gcloud container clusters describe platform-cluster --region=REGION

# Check Cloud SQL is RUNNABLE
gcloud sql instances describe platform-mysql-prod

# Check Terraform state is clean (no pending changes)
terraform plan
# Expected: "No changes. Your infrastructure matches the configuration."
```

## Safety Rules

1. **Never apply from a local machine to prod without a plan review.** Use `-out=tfplan` and review before applying.

2. **Never run `terraform apply -auto-approve` on prod.** This bypasses the confirmation prompt.

3. **Never delete the GCS state bucket.** This is the single source of truth for all managed resources. Losing it requires manual import of every resource.

4. **For destructive changes**, use targeted apply first:
   ```bash
   terraform apply -target=module.gke tfplan
   ```

5. **State lock:** If a previous apply was interrupted, the state may be locked. Investigate the lock before forcing removal:
   ```bash
   terraform force-unlock <LOCK_ID>
   ```
   Only unlock if you are certain no other process is running.

## Module Version Pinning

Provider versions are pinned in `versions.tf`. Do not use `~>` without understanding its upper bound. For stability, pin to a minor version:

```hcl
google = {
  source  = "hashicorp/google"
  version = "~> 5.0"   # allows 5.x but not 6.0
}
```

Upgrade providers intentionally, test on dev first.
