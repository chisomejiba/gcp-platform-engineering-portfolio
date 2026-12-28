output "repository_id" {
  value = google_artifact_registry_repository.main.repository_id
}

output "registry_url" {
  description = "Base URL for docker push/pull (e.g. us-central1-docker.pkg.dev/PROJECT/platform-registry)"
  value       = "${var.location}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.main.repository_id}"
}
