variable "project_id" {
  description = "GCP project ID"
  type        = string
}

variable "app_namespace" {
  description = "Kubernetes namespace where application pods run"
  type        = string
  default     = "platform-app"
}
