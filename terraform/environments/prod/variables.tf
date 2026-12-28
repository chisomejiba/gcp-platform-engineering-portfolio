variable "project_id" {
  description = "GCP project ID"
  type        = string
}

variable "region" {
  description = "Primary GCP region"
  type        = string
  default     = "us-central1"
}

variable "cluster_name" {
  type    = string
  default = "platform-prod-autopilot"
}

variable "db_instance_name" {
  type    = string
  default = "platform-mysql-prod"
}

variable "redis_instance_name" {
  type    = string
  default = "platform-redis-prod"
}

variable "redis_memory_gb" {
  type    = number
  default = 1
}

variable "vpc_network" {
  description = "Self-link of the VPC network"
  type        = string
}

variable "sql_user_password" {
  description = "Cloud SQL application user password — provide via CI/CD secret, never hardcoded"
  type        = string
  sensitive   = true
}

variable "alert_email" {
  description = "Email address for monitoring alert notifications"
  type        = string
}
