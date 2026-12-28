# Terraform Infrastructure

## Module Structure

| Module | Purpose |
|---|---|
| `modules/gke-autopilot` | GKE Autopilot cluster with Workload Identity and GMP |
| `modules/cloud-sql` | Cloud SQL MySQL with private IP, SSL enforcement, PITR |
| `modules/artifact-registry` | Docker registry with cleanup policies |
| `modules/cloud-armor` | WAF policy — 5 OWASP rules + rate limiting |
| `modules/iam` | Service accounts, Workload Identity bindings, audit logging |
| `modules/memorystore` | Redis (private VPC, no TLS — see module comments) |

## Environments

```
environments/
├── dev/    # db-g1-small, 7-day backups, no Cloud Armor
└── prod/   # db-custom-1-3840, 30-day backups + PITR, Cloud Armor attached
```

## Usage

### Prerequisites
1. Create the GCS state bucket:
   ```bash
   gsutil mb -l us-central1 gs://YOUR_PROJECT_ID-terraform-state
   gsutil versioning set on gs://YOUR_PROJECT_ID-terraform-state
   ```

2. Copy and fill in variables:
   ```bash
   cd environments/prod
   cp terraform.tfvars.example terraform.tfvars
   # Edit terraform.tfvars with real values
   ```

3. Authenticate:
   ```bash
   gcloud auth application-default login
   ```

### Workflow
```bash
terraform init
terraform fmt -check           # Validate formatting
terraform validate             # Validate configuration
terraform plan -out=tfplan     # Review changes — ALWAYS review before apply
terraform apply tfplan         # Apply only after plan review
```

**Never run `terraform apply` without reviewing the plan output first.**

See [../docs/terraform-workflow.md](../docs/terraform-workflow.md) for the full review process.
