module "iam" {
  source        = "../../modules/iam"
  project_id    = var.project_id
  app_namespace = "platform-app"
}

module "artifact_registry" {
  source        = "../../modules/artifact-registry"
  project_id    = var.project_id
  location      = var.region
  repository_id = "platform-registry"
  env           = "prod"
}

module "gke" {
  source       = "../../modules/gke-autopilot"
  project_id   = var.project_id
  region       = var.region
  cluster_name = var.cluster_name
}

module "cloud_sql" {
  source                = "../../modules/cloud-sql"
  project_id            = var.project_id
  region                = var.region
  instance_name         = var.db_instance_name
  database_version      = "MYSQL_8_4"
  tier                  = "db-custom-1-3840"
  availability_type     = "ZONAL"
  vpc_network           = var.vpc_network
  backup_retained_count = 30
  db_user_password      = var.sql_user_password
}

module "memorystore" {
  source         = "../../modules/memorystore"
  project_id     = var.project_id
  region         = var.region
  instance_name  = var.redis_instance_name
  memory_size_gb = var.redis_memory_gb
  location_id    = "${var.region}-a"
  tier           = "BASIC"
  env            = "prod"
}

module "cloud_armor" {
  source      = "../../modules/cloud-armor"
  project_id  = var.project_id
  policy_name = "platform-prod-armor"
}
