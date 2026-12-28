variable "project_id" { type = string }
variable "region" { type = string; default = "us-central1" }
variable "cluster_name" { type = string; default = "platform-dev-autopilot" }
variable "db_instance_name" { type = string; default = "platform-mysql-dev" }
variable "redis_instance_name" { type = string; default = "platform-redis-dev" }
variable "vpc_network" { type = string }
variable "sql_user_password" { type = string; sensitive = true }
