resource "google_container_cluster" "main" {
  name     = var.cluster_name
  location = var.region
  project  = var.project_id

  enable_autopilot = true

  network    = var.network
  subnetwork = var.subnetwork

  # Workload Identity — pods exchange K8s SA tokens for GCP access tokens.
  # This eliminates service account key files from the cluster entirely.
  workload_identity_config {
    workload_pool = "${var.project_id}.svc.id.goog"
  }

  # Disable legacy authentication methods — Workload Identity is the only auth path.
  master_auth {
    client_certificate_config {
      issue_client_certificate = false
    }
  }

  # Capture both system and workload logs for full observability.
  logging_config {
    enable_components = ["SYSTEM_COMPONENTS", "WORKLOADS"]
  }

  # Enable Google Managed Prometheus so pods with PodMonitoring resources
  # are scraped automatically without running a self-managed Prometheus stack.
  monitoring_config {
    enable_components = [
      "SYSTEM_COMPONENTS",
      "POD",
      "DEPLOYMENT",
      "STATEFULSET",
      "STORAGE",
      "HPA",
    ]
    managed_prometheus {
      enabled = true
    }
  }

  # REGULAR channel: tested releases, 2–3 week lag from upstream.
  # Avoids RAPID (too bleeding-edge for prod) and STABLE (too far behind).
  release_channel {
    channel = "REGULAR"
  }

  # Prevent accidental cluster deletion via terraform destroy.
  # Set to false only when intentionally tearing down the environment.
  deletion_protection = true

  lifecycle {
    # GKE sets master version on cluster creation; ignore subsequent drift.
    ignore_changes = [min_master_version]
  }
}
