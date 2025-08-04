# Copy development environment for production
cp -r ../dev/* .

# Update variables for production
cat > terraform.tfvars << EOF
# Google Cloud Configuration
project_id = "your-prod-project-id"
region     = "us-central1"
zone       = "us-central1-a"

# Environment Configuration
environment = "prod"

# Networking
vpc_cidr              = "10.2.0.0/16"
private_subnet_cidr   = "10.2.1.0/24"
public_subnet_cidr    = "10.2.2.0/24"
authorized_networks   = ["10.2.0.0/16"]

# Database Configuration
db_instance_tier     = "db-custom-4-15360"  # 4 vCPU, 15GB RAM
db_disk_size        = 100                   # GB
db_backup_enabled   = true
db_ha_enabled       = true                  # High availability

# Cloud Run Configuration
cloud_run_cpu       = "2000m"              # 2 vCPU
cloud_run_memory    = "2Gi"                # 2GB
cloud_run_min_scale = 3                    # Always have 3 instances
cloud_run_max_scale = 100                  # Maximum instances

# Storage Configuration
storage_location = "US"
storage_class    = "STANDARD"

# Monitoring Configuration
notification_email = "alerts@yourcompany.com"

# Security Configuration
allowed_source_ranges = ["10.2.0.0/16"]            # VPC only
cors_origins         = ["https://yourcompany.com"]  # Production domain only

# Custom Labels
labels = {
  environment = "prod"
  team        = "platform"
  project     = "cloudrun-demo"
  managed-by  = "terraform"
  criticality = "high"
}
EOF
