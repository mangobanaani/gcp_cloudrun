# Sandbox Environment - Safe Testing
# This environment is for testing CI/CD pipeline and infrastructure changes
# It uses minimal resources and can be safely created/destroyed

locals {
  environment = "sandbox"

  # Use minimal resources for sandbox
  labels = {
    environment = local.environment
    managed-by  = "terraform"
    purpose     = "testing"
    auto-delete = "true" # Indicates this can be auto-deleted
  }
}

# Random suffix for unique naming
resource "random_id" "suffix" {
  byte_length = 4
}

# Networking Module - Minimal setup
module "networking" {
  source = "../../modules/networking"

  project_id  = var.project_id
  environment = local.environment
  region      = var.region

  # Use smaller CIDR ranges for sandbox
  vpc_cidr            = "10.200.0.0/16"
  private_subnet_cidr = "10.200.1.0/24"
  public_subnet_cidr  = "10.200.2.0/24"

  # Domain configuration (use sandbox subdomain)
  domain_name      = var.domain_name
  subdomain_prefix = "sandbox-${random_id.suffix.hex}"

  # Disable CDN for sandbox to save costs
  enable_cdn      = false
  ssl_policy_name = ""

  labels = local.labels
}

# Cloud Run Module - Single minimal service
module "cloud_run" {
  source = "../../modules/cloud-run"

  project_id  = var.project_id
  environment = local.environment
  region      = var.region

  # Minimal Cloud Run configuration
  services = {
    web = {
      image         = "gcr.io/cloudrun/hello" # Use Hello World image
      port          = 8080
      cpu_limit     = "0.5"
      memory_limit  = "512Mi"
      min_instances = 0
      max_instances = 2
      env_vars = {
        ENVIRONMENT = local.environment
        TEST_MODE   = "true"
      }
      allow_unauthenticated = true
    }
  }

  vpc_connector_name = module.networking.vpc_connector_name
  labels             = local.labels
}

# Storage Module - Minimal bucket
module "storage" {
  source = "../../modules/storage"

  project_id  = var.project_id
  environment = local.environment
  region      = var.region

  # Single bucket for testing
  buckets = {
    test = {
      location      = var.region
      storage_class = "STANDARD"
      versioning    = false
      lifecycle_rules = [
        {
          action = {
            type = "Delete"
          }
          condition = {
            age = 7 # Delete after 7 days
          }
        }
      ]
    }
  }

  labels = local.labels
}

# Security Module - Basic security for testing
module "security" {
  source = "../../modules/security"

  project_id  = var.project_id
  environment = local.environment

  # Relaxed rate limiting for testing
  rate_limit_count            = 1000
  rate_limit_interval_sec     = 60
  rate_limit_ban_duration_sec = 300

  # No geographic restrictions for sandbox
  allowed_country_codes = []
  blocked_country_codes = []

  # Minimal notification channels
  notification_channels = []

  labels = local.labels
}

# Monitoring Module - Basic monitoring
module "monitoring" {
  source = "../../modules/monitoring"

  project_id         = var.project_id
  environment        = local.environment
  notification_email = var.notification_email

  # Relaxed SLOs for testing
  enable_cost_alerts = false

  labels = local.labels
}

# Pub/Sub Module - Single topic for testing
module "pubsub" {
  source = "../../modules/pubsub"

  project_id  = var.project_id
  environment = local.environment

  topics = {
    test-events = {
      message_retention_duration = "86400s" # 1 day
    }
  }

  subscriptions = {
    test-events-sub = {
      topic_name           = "test-events"
      ack_deadline_seconds = 20
    }
  }

  labels = local.labels
}

# Output important information
output "sandbox_info" {
  description = "Sandbox environment information"
  value = {
    environment      = local.environment
    suffix           = random_id.suffix.hex
    subdomain        = "sandbox-${random_id.suffix.hex}.${var.domain_name}"
    load_balancer_ip = module.networking.load_balancer_ip
    cloud_run_urls   = module.cloud_run.service_urls
    storage_buckets  = module.storage.bucket_names
    pubsub_topics    = module.pubsub.topic_names
    created_at       = timestamp()
    auto_delete      = true
  }
}

output "cleanup_command" {
  description = "Command to cleanup this sandbox environment"
  value       = "terraform destroy -auto-approve"
}

output "test_urls" {
  description = "URLs for testing the deployed services"
  value = {
    web_service  = "https://sandbox-${random_id.suffix.hex}.${var.domain_name}"
    health_check = "https://sandbox-${random_id.suffix.hex}.${var.domain_name}/health"
  }
}
