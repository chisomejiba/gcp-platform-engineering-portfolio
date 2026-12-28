output "admin_service_account_email" {
  value = google_service_account.admin_service.email
}

output "consumer_service_account_email" {
  value = google_service_account.consumer_service.email
}

output "gateway_service_account_email" {
  value = google_service_account.api_gateway.email
}

output "deployer_service_account_email" {
  value = google_service_account.platform_deployer.email
}

output "grafana_reader_email" {
  value = google_service_account.grafana_reader.email
}
