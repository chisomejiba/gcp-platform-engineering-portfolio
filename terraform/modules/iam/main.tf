# ── Service Accounts ──────────────────────────────────────────────────────────
# One SA per concern. No SA has Editor or Owner on the project.

resource "google_service_account" "external_secrets" {
  account_id   = "external-secrets-sa"
  display_name = "External Secrets Operator"
  description  = "Used by ESO to read secrets from Secret Manager via Workload Identity"
  project      = var.project_id
}

resource "google_service_account" "platform_deployer" {
  account_id   = "platform-deployer"
  display_name = "Platform CI/CD Deployer"
  description  = "Used by GitLab CI to push images to Artifact Registry and trigger K8s rollouts"
  project      = var.project_id
}

resource "google_service_account" "admin_service" {
  account_id   = "platform-admin-sa"
  display_name = "Admin Service"
  description  = "Runtime SA for the admin-service pod"
  project      = var.project_id
}

resource "google_service_account" "consumer_service" {
  account_id   = "platform-consumer-sa"
  display_name = "Consumer Service"
  description  = "Runtime SA for the consumer-service pod"
  project      = var.project_id
}

resource "google_service_account" "api_gateway" {
  account_id   = "platform-gateway-sa"
  display_name = "API Gateway"
  description  = "Runtime SA for the api-gateway pod"
  project      = var.project_id
}

resource "google_service_account" "backup" {
  account_id   = "platform-backup-sa"
  display_name = "DB Backup SA"
  description  = "Used by the Cloud SQL backup CronJob"
  project      = var.project_id
}

resource "google_service_account" "grafana_reader" {
  account_id   = "grafana-cloud-reader"
  display_name = "Grafana Cloud Monitoring Reader"
  description  = "Allows Grafana Cloud to read GMP metrics"
  project      = var.project_id
}

# ── Project-level IAM bindings ────────────────────────────────────────────────

# ESO reads secrets
resource "google_project_iam_member" "eso_secret_accessor" {
  project = var.project_id
  role    = "roles/secretmanager.secretAccessor"
  member  = "serviceAccount:${google_service_account.external_secrets.email}"
}

# CI/CD deployer: push images + update K8s deployments
resource "google_project_iam_member" "deployer_artifact_writer" {
  project = var.project_id
  role    = "roles/artifactregistry.writer"
  member  = "serviceAccount:${google_service_account.platform_deployer.email}"
}

resource "google_project_iam_member" "deployer_container_developer" {
  project = var.project_id
  role    = "roles/container.developer"
  member  = "serviceAccount:${google_service_account.platform_deployer.email}"
}

# admin-service: secrets + Cloud SQL
resource "google_project_iam_member" "admin_secret_accessor" {
  project = var.project_id
  role    = "roles/secretmanager.secretAccessor"
  member  = "serviceAccount:${google_service_account.admin_service.email}"
}

resource "google_project_iam_member" "admin_cloudsql_client" {
  project = var.project_id
  role    = "roles/cloudsql.client"
  member  = "serviceAccount:${google_service_account.admin_service.email}"
}

# consumer-service: secrets + Cloud SQL
resource "google_project_iam_member" "consumer_secret_accessor" {
  project = var.project_id
  role    = "roles/secretmanager.secretAccessor"
  member  = "serviceAccount:${google_service_account.consumer_service.email}"
}

resource "google_project_iam_member" "consumer_cloudsql_client" {
  project = var.project_id
  role    = "roles/cloudsql.client"
  member  = "serviceAccount:${google_service_account.consumer_service.email}"
}

# api-gateway: secrets only (no direct DB access — routes through backend services)
resource "google_project_iam_member" "gateway_secret_accessor" {
  project = var.project_id
  role    = "roles/secretmanager.secretAccessor"
  member  = "serviceAccount:${google_service_account.api_gateway.email}"
}

# Grafana reads GMP metrics
resource "google_project_iam_member" "grafana_monitoring_viewer" {
  project = var.project_id
  role    = "roles/monitoring.viewer"
  member  = "serviceAccount:${google_service_account.grafana_reader.email}"
}

# ── Audit Logging ─────────────────────────────────────────────────────────────

# GKE: log admin reads and write events.
# DATA_READ is excluded — it logs every lease renewal and configmap watch
# from internal controllers, producing extreme noise with no security value.
resource "google_project_iam_audit_config" "gke_audit" {
  project = var.project_id
  service = "container.googleapis.com"

  audit_log_config {
    log_type = "ADMIN_READ"
  }
  audit_log_config {
    log_type = "DATA_WRITE"
  }
}

# Secret Manager: log all access — who reads what secret and when.
resource "google_project_iam_audit_config" "secretmanager_audit" {
  project = var.project_id
  service = "secretmanager.googleapis.com"

  audit_log_config {
    log_type = "ADMIN_READ"
  }
  audit_log_config {
    log_type = "DATA_READ"
  }
  audit_log_config {
    log_type = "DATA_WRITE"
  }
}

# ── Workload Identity bindings ─────────────────────────────────────────────────
# Maps each Kubernetes Service Account (KSA) to its GCP Service Account.
# The pattern: pod uses KSA token → GKE exchanges for GCP access token → no key files.

resource "google_service_account_iam_member" "eso_wi" {
  service_account_id = google_service_account.external_secrets.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${var.project_id}.svc.id.goog[external-secrets/external-secrets]"
}

resource "google_service_account_iam_member" "admin_wi" {
  service_account_id = google_service_account.admin_service.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${var.project_id}.svc.id.goog[${var.app_namespace}/platform-admin-sa]"
}

resource "google_service_account_iam_member" "consumer_wi" {
  service_account_id = google_service_account.consumer_service.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${var.project_id}.svc.id.goog[${var.app_namespace}/platform-consumer-sa]"
}

resource "google_service_account_iam_member" "gateway_wi" {
  service_account_id = google_service_account.api_gateway.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${var.project_id}.svc.id.goog[${var.app_namespace}/platform-gateway-sa]"
}
