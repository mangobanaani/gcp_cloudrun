# Staging Environment
# Production-like environment for final testing before production deployment

locals {
  environment = "stage"

  labels = {
    environment = local.environment
    managed-by  = "terraform"
    project     = var.project_id
  }
}

# Networking Module
module "networking" {
  source = "../../modules/networking"

  project_id          = var.project_id
  environment         = local.environment
  region              = var.region
  vpc_cidr            = "10.1.0.0/16"
  private_subnet_cidr = "10.1.1.0/24"
  public_subnet_cidr  = "10.1.2.0/24"

  # Domain configuration
  domain_name      = var.domain_name
  subdomain_prefix = "" # Use environment prefix
  enable_cdn       = true
  ssl_policy_name  = ""

  labels = local.labels
}

# Cloud Run Module
module "cloud_run" {
  source = "../../modules/cloud-run"

  project_id  = var.project_id
  environment = local.environment
  region      = var.region

  services = {
    web = {
      image         = "gcr.io/${var.project_id}/web-service:stage"
      port          = 8080
      cpu_limit     = "1"
      memory_limit  = "1Gi"
      min_instances = 1
      max_instances = 10
      env_vars = {
        ENVIRONMENT  = local.environment
        DATABASE_URL = module.database.connection_string
      }
      allow_unauthenticated = true
    }

    api = {
      image         = "gcr.io/${var.project_id}/api-service:stage"
      port          = 8080
      cpu_limit     = "1"
      memory_limit  = "1Gi"
      min_instances = 1
      max_instances = 10
      env_vars = {
        ENVIRONMENT  = local.environment
        DATABASE_URL = module.database.connection_string
      }
      allow_unauthenticated = false
    }
  }

  vpc_connector_name = module.networking.vpc_connector_name
  labels             = local.labels
}

# Database Module
module "database" {
  source = "../../modules/database"

  project_id  = var.project_id
  environment = local.environment
  region      = var.region

  instance_tier  = "db-custom-2-4096" # 2 CPU, 4GB RAM
  disk_size      = 100
  backup_enabled = true
  ha_enabled     = true

  database_name = "app_stage"
  vpc_network   = module.networking.vpc_network_name

  labels = local.labels
}

# Storage Module
module "storage" {
  source = "../../modules/storage"

  project_id  = var.project_id
  environment = local.environment
  region      = var.region

  buckets = {
    app-data = {
      location      = var.region
      storage_class = "STANDARD"
      versioning    = true
      lifecycle_rules = [
        {
          action = {
            type          = "SetStorageClass"
            storage_class = "NEARLINE"
          }
          condition = {
            age = 30
          }
        },
        {
          action = {
            type = "Delete"
          }
          condition = {
            age = 365
          }
        }
      ]
    }

    backups = {
      location      = "US"
      storage_class = "COLDLINE"
      versioning    = true
      lifecycle_rules = [
        {
          action = {
            type = "Delete"
          }
          condition = {
            age = 90
          }
        }
      ]
    }
  }

  labels = local.labels
}

# Security Module
module "security" {
  source = "../../modules/security"

  project_id  = var.project_id
  environment = local.environment

  # Production-like security settings
  rate_limit_count            = 100
  rate_limit_interval_sec     = 60
  rate_limit_ban_duration_sec = 600

  allowed_country_codes = ["US", "CA", "GB", "DE", "FR"]
  blocked_country_codes = ["CN", "RU", "KP"]

  notification_channels = []

  labels = local.labels
}

# Monitoring Module
module "monitoring" {
  source = "../../modules/monitoring"

  project_id         = var.project_id
  environment        = local.environment
  notification_email = var.notification_email

  # Enable comprehensive monitoring for staging
  enable_cost_alerts = true

  labels = local.labels
}

# Pub/Sub Module
module "pubsub" {
  source = "../../modules/pubsub"

  project_id  = var.project_id
  environment = local.environment

  topics = {
    user-events = {
      message_retention_duration = "604800s" # 7 days
    }

    system-events = {
      message_retention_duration = "259200s" # 3 days
    }
  }

  subscriptions = {
    user-events-processor = {
      topic_name           = "user-events"
      ack_deadline_seconds = 60
    }

    system-events-processor = {
      topic_name           = "system-events"
      ack_deadline_seconds = 30
    }
  }

  labels = local.labels
}

# Cloud Functions Module
module "cloud_function" {
  source = "../../modules/cloud-function"

  project_id  = var.project_id
  environment = local.environment
  region      = var.region

  functions = {
    event-processor = {
      source_bucket = module.storage.bucket_names["app-data"]
      entry_point   = "processEvent"
      runtime       = "nodejs18"
      memory        = 256
      timeout       = 60
      env_vars = {
        ENVIRONMENT  = local.environment
        DATABASE_URL = module.database.connection_string
      }
    }
  }

  vpc_connector = module.networking.vpc_connector_name
  labels        = local.labels
}

# Cloud Run Jobs Module
module "cloud_run_job" {
  source = "../../modules/cloud-run-job"

  project_id  = var.project_id
  environment = local.environment
  region      = var.region

  jobs = {
    data-migration = {
      image        = "gcr.io/${var.project_id}/data-migration:stage"
      cpu_limit    = "2"
      memory_limit = "2Gi"
      task_count   = 1
      parallelism  = 1
      env_vars = {
        ENVIRONMENT  = local.environment
        DATABASE_URL = module.database.connection_string
      }
    }

    cleanup = {
      image        = "gcr.io/${var.project_id}/cleanup:stage"
      cpu_limit    = "1"
      memory_limit = "512Mi"
      task_count   = 1
      parallelism  = 1
      env_vars = {
        ENVIRONMENT = local.environment
        BUCKET_NAME = module.storage.bucket_names["app-data"]
      }
    }
  }

  vpc_connector_name = module.networking.vpc_connector_name
  labels             = local.labels
}
