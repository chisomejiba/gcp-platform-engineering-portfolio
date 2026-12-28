resource "google_redis_instance" "main" {
  name           = var.instance_name
  project        = var.project_id
  region         = var.region
  tier           = var.tier
  memory_size_gb = var.memory_size_gb
  location_id    = var.location_id

  # TLS DECISION: TLS is intentionally disabled on this instance.
  #
  # Context: This Redis instance is on a private VPC with no public endpoint.
  # Network-level encryption (VPC private traffic) is considered sufficient.
  # The application client library used does not implement TLS for Redis,
  # and enabling TLS on Memorystore without a compatible client causes
  # connection failures that are non-obvious to debug.
  #
  # If TLS is required: the client library must be updated to support
  # `ssl_context` / `tls=True` before enabling it here. Enabling TLS on
  # an existing instance requires delete + recreate (no in-place toggle).
  transit_encryption_mode = "DISABLED"

  redis_version = "REDIS_7_0"

  labels = {
    env     = var.env
    managed = "terraform"
  }
}
