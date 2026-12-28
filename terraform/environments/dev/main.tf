module "artifact_registry" {
  source        = "../../modules/artifact-registry"
  project_id    = var.project_id
  location      = var.region
  repository_id = "platform-registry-dev"
  env           = "dev"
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
  tier                  = "db-g1-small"       # Smaller tier for dev — ~$8/month vs $50
  availability_type     = "ZONAL"
  vpc_network           = var.vpc_network
  backup_retained_count = 7
  db_user_password      = var.sql_user_password
}

module "memorystore" {
  source         = "../../modules/memorystore"
  project_id     = var.project_id
  region         = var.region
  instance_name  = var.redis_instance_name
  memory_size_gb = 1
  location_id    = "${var.region}-a"
  tier           = "BASIC"
  env            = "dev"
}
