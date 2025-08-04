# Local values for consistent naming
locals {
  name_prefix = "${var.environment}-cloudrun"
  common_labels = merge(var.labels, {
    environment = var.environment
  })
}

# Networking Module
module "networking" {
  source = "../../modules/networking"

  project_id          = var.project_id
  region              = var.region
  environment         = var.environment
  vpc_cidr            = var.vpc_cidr
  private_subnet_cidr = var.private_subnet_cidr
  public_subnet_cidr  = var.public_subnet_cidr
  domain_name         = var.domain_name
  subdomain_prefix    = var.subdomain_prefix
  enable_cdn          = var.enable_cdn
  labels              = local.common_labels
}

# Database Module
module "database" {
  source = "../../modules/database"

  project_id          = var.project_id
  region              = var.region
  environment         = var.environment
  vpc_id              = module.networking.vpc_id
  private_subnet_id   = module.networking.private_subnet_id
  instance_tier       = var.db_instance_tier
  disk_size           = var.db_disk_size
  backup_enabled      = var.db_backup_enabled
  ha_enabled          = var.db_ha_enabled
  authorized_networks = var.authorized_networks
  labels              = local.common_labels
}

# Storage Module
module "storage" {
  source = "../../modules/storage"

  project_id       = var.project_id
  region           = var.region
  environment      = var.environment
  storage_location = var.storage_location
  storage_class    = var.storage_class
  cors_origins     = var.cors_origins
  labels           = local.common_labels
}

# Pub/Sub Module
module "pubsub" {
  source = "../../modules/pubsub"

  project_id  = var.project_id
  environment = var.environment
  labels      = local.common_labels
}

# Security Module (Cloud Armor)
module "security" {
  source = "../../modules/security"

  project_id            = var.project_id
  environment           = var.environment
  allowed_source_ranges = var.allowed_source_ranges
  labels                = local.common_labels
}

# Cloud Run Services
module "cloud_run_services" {
  source = "../../modules/cloud-run"

  project_id       = var.project_id
  region           = var.region
  environment      = var.environment
  vpc_connector_id = module.networking.vpc_connector_id
  db_connection    = module.database.connection_name

  services = {
    web = {
      image                 = "gcr.io/cloudrun/hello" # Placeholder image
      port                  = 8080
      cpu_limit             = var.cloud_run_cpu
      memory_limit          = var.cloud_run_memory
      min_instances         = var.cloud_run_min_scale
      max_instances         = var.cloud_run_max_scale
      env_vars              = {}
      allow_unauthenticated = true
    }
    api = {
      image                 = "gcr.io/cloudrun/hello" # Placeholder image
      port                  = 8080
      cpu_limit             = var.cloud_run_cpu
      memory_limit          = var.cloud_run_memory
      min_instances         = var.cloud_run_min_scale
      max_instances         = var.cloud_run_max_scale
      env_vars              = {}
      allow_unauthenticated = false
    }
  }

  environment_vars = {
    DATABASE_URL   = module.database.database_url
    STORAGE_BUCKET = module.storage.app_bucket_name
    PUBSUB_TOPIC   = module.pubsub.main_topic_name
  }
  secret_vars = {
    DB_PASSWORD = module.database.password_secret_name
  }
  labels = local.common_labels

  depends_on = [module.networking, module.database]
}

# Cloud Run Job for Data Processing
module "data_processing_job" {
  source = "../../modules/cloud-run-job"

  project_id       = var.project_id
  region           = var.region
  environment      = var.environment
  job_name         = "data-processing"
  image_url        = "gcr.io/cloudrun/hello" # Placeholder image
  cpu              = "2000m"
  memory           = "1Gi"
  task_count       = 1
  parallelism      = 1
  vpc_connector_id = module.networking.vpc_connector_id
  environment_vars = {
    DATABASE_URL        = module.database.database_url
    STORAGE_BUCKET      = module.storage.app_bucket_name
    PUBSUB_SUBSCRIPTION = module.pubsub.main_subscription_name
  }
  secret_vars = {
    DB_PASSWORD = module.database.password_secret_name
  }
  labels = local.common_labels

  depends_on = [module.networking, module.database]
}

# Cloud Function for Event Processing
module "event_processor" {
  source = "../../modules/cloud-function"

  project_id       = var.project_id
  region           = var.region
  environment      = var.environment
  function_name    = "event-processor"
  source_bucket    = module.storage.functions_bucket_name
  entry_point      = "processEvent"
  runtime          = "python39"
  vpc_connector_id = module.networking.vpc_connector_id
  environment_vars = {
    DATABASE_URL   = module.database.database_url
    STORAGE_BUCKET = module.storage.app_bucket_name
  }
  secret_vars = {
    DB_PASSWORD = module.database.password_secret_name
  }
  event_trigger = {
    event_type = "google.pubsub.topic.publish"
    resource   = module.pubsub.main_topic_name
  }
  labels = local.common_labels

  depends_on = [module.networking, module.database, module.pubsub]
}

# Cloud Scheduler Jobs
resource "google_cloud_scheduler_job" "data_sync" {
  name             = "${local.name_prefix}-data-sync"
  description      = "Trigger data synchronization job"
  schedule         = "0 2 * * *" # Daily at 2 AM
  time_zone        = "UTC"
  attempt_deadline = "320s"

  retry_config {
    retry_count = 3
  }

  http_target {
    http_method = "POST"
    uri         = "${module.data_processing_job.job_url}:run"

    oauth_token {
      service_account_email = module.data_processing_job.service_account_email
    }
  }
}

# Monitoring Module
module "monitoring" {
  source = "../../modules/monitoring"

  project_id         = var.project_id
  environment        = var.environment
  notification_email = var.notification_email
  cloud_run_services = values(module.cloud_run_services.service_names)
  cloud_run_jobs     = [module.data_processing_job.job_name]
  cloud_functions    = [module.event_processor.function_name]
  database_instance  = module.database.instance_name
  labels             = local.common_labels
}
