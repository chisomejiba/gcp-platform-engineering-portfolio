variable "project_id" {
  description = "GCP project ID"
  type        = string
}

variable "policy_name" {
  description = "Name for the Cloud Armor security policy"
  type        = string
  default     = "platform-prod-armor"
}
