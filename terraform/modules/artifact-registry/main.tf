resource "google_artifact_registry_repository" "main" {
  project       = var.project_id
  location      = var.location
  repository_id = var.repository_id
  format        = "DOCKER"
  description   = "Container images for platform services"

  # Cleanup policy: keep the 5 most recent tagged images per package.
  # Prevents unbounded storage growth without manual intervention.
  cleanup_policies {
    id     = "keep-5-tagged"
    action = "KEEP"
    condition {
      tag_state             = "TAGGED"
      newer_version_count   = 5
    }
  }

  cleanup_policies {
    id     = "delete-untagged-after-30d"
    action = "DELETE"
    condition {
      tag_state  = "UNTAGGED"
      older_than = "2592000s" # 30 days
    }
  }

  labels = {
    managed = "terraform"
    env     = var.env
  }
}
