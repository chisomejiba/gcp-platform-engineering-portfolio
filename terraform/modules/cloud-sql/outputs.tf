output "instance_name" {
  value = google_sql_database_instance.main.name
}

output "connection_name" {
  description = "Used in Cloud SQL Auth Proxy --instance arg"
  value       = google_sql_database_instance.main.connection_name
}

output "private_ip" {
  value = google_sql_database_instance.main.private_ip_address
}
