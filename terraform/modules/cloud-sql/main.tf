resource "google_sql_database_instance" "main" {
  name             = var.instance_name
  project          = var.project_id
  region           = var.region
  database_version = var.database_version

  # Prevent accidental deletion
  deletion_protection = true

  settings {
    tier              = var.tier
    availability_type = var.availability_type

    # Enforce encrypted connections only — no unencrypted MySQL connections accepted.
    ip_configuration {
      ssl_mode        = "ENCRYPTED_ONLY"
      ipv4_enabled    = false          # No public IP — private VPC only
      private_network = var.vpc_network
    }

    backup_configuration {
      enabled                        = true
      binary_log_enabled             = true  # Required for PITR
      start_time                     = "02:00"
      transaction_log_retention_days = 7
      backup_retention_settings {
        retained_backups = var.backup_retained_count
        retention_unit   = "COUNT"
      }
    }

    # Scheduled maintenance during low-traffic window
    maintenance_window {
      day          = 7   # Sunday
      hour         = 5   # 05:00 UTC
      update_track = "stable"
    }

    database_flags {
      name  = "slow_query_log"
      value = "on"
    }

    database_flags {
      name  = "long_query_time"
      value = "2"
    }

    insights_config {
      query_insights_enabled  = true
      query_string_length     = 1024
      record_application_tags = true
      record_client_address   = false
    }
  }
}

resource "google_sql_database" "app" {
  name     = var.database_name
  instance = google_sql_database_instance.main.name
  project  = var.project_id
}

resource "google_sql_user" "app" {
  name     = var.db_user
  instance = google_sql_database_instance.main.name
  password = var.db_user_password
  project  = var.project_id
}
