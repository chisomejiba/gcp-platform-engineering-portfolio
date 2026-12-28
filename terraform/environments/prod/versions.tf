terraform {
  required_version = ">= 1.6.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
  }

  # Remote state — store tfstate in GCS so it is shared across team members
  # and never committed to Git.
  #
  # Before running terraform init, create the bucket:
  #   gsutil mb -l us-central1 gs://YOUR_PROJECT_ID-terraform-state
  #   gsutil versioning set on gs://YOUR_PROJECT_ID-terraform-state
  #
  backend "gcs" {
    bucket = "YOUR_PROJECT_ID-terraform-state"
    prefix = "platform/prod"
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}
