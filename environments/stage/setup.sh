# Copy development environment for stage
cp -r ../dev/* .

# Update variables for staging
cat > terraform.tfvars << EOF
# Google Cloud Configuration
project_id = "your-stage-project-id"
region     = "us-central1"
zone       = "us-central1-a"

# Environment Configuration
environment = "stage"

# Networking
vpc_cidr              = "10.1.0.0/16"
private_subnet_cidr   = "10.1.1.0/24"
public_subnet_cidr    = "10.1.2.0/24"
authorized_networks   = ["10.1.0.0/16"]

# Database Configuration
db_instance_tier     = "db-custom-1-3840"  # 1 vCPU, 3.75GB RAM
db_disk_size        = 20                   # GB
db_backup_enabled   = true
db_ha_enabled       = false                # Enable for production

# Cloud Run Configuration
cloud_run_cpu       = "1000m"             # 1 vCPU
cloud_run_memory    = "1Gi"               # 1GB
cloud_run_min_scale = 1                   # Always have 1 instance
cloud_run_max_scale = 20                  # Maximum instances

# Storage Configuration
storage_location = "US"
storage_class    = "STANDARD"

# Monitoring Configuration
notification_email = "alerts@yourcompany.com"

# Security Configuration
allowed_source_ranges = ["10.1.0.0/16", "35.235.240.0/20"]  # VPC + IAP
cors_origins         = ["https://stage.yourcompany.com"]     # Restrict origins

# Custom Labels
labels = {
  environment = "stage"
  team        = "platform"
  project     = "cloudrun-demo"
  managed-by  = "terraform"
}
EOF
