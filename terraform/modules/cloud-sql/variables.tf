variable "project_id" {
  type = string
}

variable "region" {
  type    = string
  default = "us-central1"
}

variable "instance_name" {
  type = string
}

variable "database_version" {
  type    = string
  default = "MYSQL_8_4"
}

variable "tier" {
  description = "Machine type. db-g1-small for dev, db-custom-1-3840 for prod"
  type        = string
  default     = "db-custom-1-3840"
}

variable "availability_type" {
  description = "ZONAL for dev, REGIONAL for prod HA"
  type        = string
  default     = "ZONAL"
}

variable "vpc_network" {
  description = "Self-link of the VPC network for private IP"
  type        = string
}

variable "backup_retained_count" {
  description = "Number of daily backups to retain"
  type        = number
  default     = 30
}

variable "database_name" {
  type    = string
  default = "appdb"
}

variable "db_user" {
  type    = string
  default = "appuser"
}

variable "db_user_password" {
  type      = string
  sensitive = true
}
