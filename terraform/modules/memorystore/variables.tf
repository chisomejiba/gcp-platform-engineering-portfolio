variable "project_id" { type = string }
variable "region" { type = string }
variable "instance_name" { type = string }
variable "memory_size_gb" { type = number; default = 1 }
variable "location_id" { type = string }
variable "tier" { type = string; default = "BASIC" }
variable "env" { type = string; default = "prod" }
