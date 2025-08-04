# Production Environment
# High-availability, secure, and scalable production deployment

locals {
  environment = "prod"

  labels = {
    environment = local.environment
    managed-by  = "terraform"
    project     = var.project_id
    criticality = "high"
  }
}

# Networking Module
module "networking" {
  source = "../../modules/networking"

  project_id          = var.project_id
  environment         = local.environment
  region              = var.region
  vpc_cidr            = "10.0.0.0/16"
  private_subnet_cidr = "10.0.1.0/24"
  public_subnet_cidr  = "10.0.2.0/24"

  # Domain configuration - use root domain for prod
  domain_name      = var.domain_name
  subdomain_prefix = "" # No prefix for production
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
      image         = "gcr.io/${var.project_id}/web-service:prod"
      port          = 8080
      cpu_limit     = "2"
      memory_limit  = "2Gi"
      min_instances = 2
      max_instances = 100
      env_vars = {
        ENVIRONMENT  = local.environment
        DATABASE_URL = module.database.connection_string
      }
      allow_unauthenticated = true
    }

    api = {
      image         = "gcr.io/${var.project_id}/api-service:prod"
      port          = 8080
      cpu_limit     = "2"
      memory_limit  = "2Gi"
      min_instances = 2
      max_instances = 50
      env_vars = {
        ENVIRONMENT  = local.environment
        DATABASE_URL = module.database.connection_string
      }
      allow_unauthenticated = false
    }

    admin = {
      image         = "gcr.io/${var.project_id}/admin-service:prod"
      port          = 8080
      cpu_limit     = "1"
      memory_limit  = "1Gi"
      min_instances = 1
      max_instances = 5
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

# Database Module - High Availability
module "database" {
  source = "../../modules/database"

  project_id  = var.project_id
  environment = local.environment
  region      = var.region

  instance_tier  = "db-custom-4-8192" # 4 CPU, 8GB RAM
  disk_size      = 500
  backup_enabled = true
  ha_enabled     = true

  database_name = "app_prod"
  vpc_network   = module.networking.vpc_network_name

  # Production-specific settings
  maintenance_window = {
    day  = 7 # Sunday
    hour = 3 # 3 AM
  }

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
      location      = "US" # Multi-region for HA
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
            type          = "SetStorageClass"
            storage_class = "COLDLINE"
          }
          condition = {
            age = 90
          }
        },
        {
          action = {
            type          = "SetStorageClass"
            storage_class = "ARCHIVE"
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
            age = 2555 # 7 years
          }
        }
      ]
    }

    static-assets = {
      location      = "US"
      storage_class = "STANDARD"
      versioning    = false
      lifecycle_rules = [
        {
          action = {
            type          = "SetStorageClass"
            storage_class = "NEARLINE"
          }
          condition = {
            age = 60
          }
        }
      ]
    }
  }

  labels = local.labels
}

# Security Module - Enhanced for Production
module "security" {
  source = "../../modules/security"

  project_id  = var.project_id
  environment = local.environment

  # Strict rate limiting for production
  rate_limit_count            = 50
  rate_limit_interval_sec     = 60
  rate_limit_ban_duration_sec = 1800 # 30 minutes

  # Geographic restrictions for production
  allowed_country_codes = ["US", "CA", "GB", "DE", "FR", "AU", "JP"]
  blocked_country_codes = ["CN", "RU", "KP", "IR"]

  notification_channels = []

  labels = local.labels
}

# Monitoring Module - Full Production Monitoring
module "monitoring" {
  source = "../../modules/monitoring"

  project_id         = var.project_id
  environment        = local.environment
  notification_email = var.notification_email

  # Enable all monitoring features for production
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

    audit-logs = {
      message_retention_duration = "2592000s" # 30 days
    }

    notifications = {
      message_retention_duration = "86400s" # 1 day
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

    audit-processor = {
      topic_name           = "audit-logs"
      ack_deadline_seconds = 120
    }

    notification-sender = {
      topic_name           = "notifications"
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
      memory        = 512
      timeout       = 300
      env_vars = {
        ENVIRONMENT  = local.environment
        DATABASE_URL = module.database.connection_string
      }
    }

    notification-handler = {
      source_bucket = module.storage.bucket_names["app-data"]
      entry_point   = "handleNotification"
      runtime       = "nodejs18"
      memory        = 256
      timeout       = 60
      env_vars = {
        ENVIRONMENT = local.environment
      }
    }

    audit-processor = {
      source_bucket = module.storage.bucket_names["app-data"]
      entry_point   = "processAuditLog"
      runtime       = "nodejs18"
      memory        = 512
      timeout       = 180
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
      image        = "gcr.io/${var.project_id}/data-migration:prod"
      cpu_limit    = "4"
      memory_limit = "4Gi"
      task_count   = 1
      parallelism  = 1
      env_vars = {
        ENVIRONMENT  = local.environment
        DATABASE_URL = module.database.connection_string
      }
    }

    daily-reports = {
      image        = "gcr.io/${var.project_id}/reports:prod"
      cpu_limit    = "2"
      memory_limit = "2Gi"
      task_count   = 1
      parallelism  = 1
      env_vars = {
        ENVIRONMENT    = local.environment
        DATABASE_URL   = module.database.connection_string
        STORAGE_BUCKET = module.storage.bucket_names["app-data"]
      }
    }

    cleanup = {
      image        = "gcr.io/${var.project_id}/cleanup:prod"
      cpu_limit    = "1"
      memory_limit = "1Gi"
      task_count   = 1
      parallelism  = 1
      env_vars = {
        ENVIRONMENT = local.environment
        BUCKET_NAME = module.storage.bucket_names["app-data"]
      }
    }

    backup = {
      image        = "gcr.io/${var.project_id}/backup:prod"
      cpu_limit    = "2"
      memory_limit = "2Gi"
      task_count   = 1
      parallelism  = 1
      env_vars = {
        ENVIRONMENT   = local.environment
        DATABASE_URL  = module.database.connection_string
        BACKUP_BUCKET = module.storage.bucket_names["backups"]
      }
    }
  }

  vpc_connector_name = module.networking.vpc_connector_name
  labels             = local.labels
}
