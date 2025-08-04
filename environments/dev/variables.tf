# Google Cloud Configuration
variable "project_id" {
  description = "The Google Cloud project ID"
  type        = string
}

variable "region" {
  description = "The Google Cloud region"
  type        = string
  default     = "us-central1"
}

variable "zone" {
  description = "The Google Cloud zone"
  type        = string
  default     = "us-central1-a"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

# Networking Variables
variable "vpc_cidr" {
  description = "CIDR range for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "private_subnet_cidr" {
  description = "CIDR range for the private subnet"
  type        = string
  default     = "10.0.1.0/24"
}

variable "public_subnet_cidr" {
  description = "CIDR range for the public subnet"
  type        = string
  default     = "10.0.2.0/24"
}

variable "authorized_networks" {
  description = "Authorized networks for database access"
  type        = list(string)
  default     = ["10.0.0.0/16"]
}

# Database Variables
variable "db_instance_tier" {
  description = "The tier for the Cloud SQL instance"
  type        = string
  default     = "db-f1-micro"
}

variable "db_disk_size" {
  description = "Disk size for the Cloud SQL instance in GB"
  type        = number
  default     = 10
}

variable "db_backup_enabled" {
  description = "Enable automated backups"
  type        = bool
  default     = true
}

variable "db_ha_enabled" {
  description = "Enable high availability"
  type        = bool
  default     = false
}

# Cloud Run Variables
variable "cloud_run_cpu" {
  description = "CPU allocation for Cloud Run services"
  type        = string
  default     = "1000m"
}

variable "cloud_run_memory" {
  description = "Memory allocation for Cloud Run services"
  type        = string
  default     = "512Mi"
}

variable "cloud_run_min_scale" {
  description = "Minimum number of instances"
  type        = number
  default     = 0
}

variable "cloud_run_max_scale" {
  description = "Maximum number of instances"
  type        = number
  default     = 10
}

# Storage Variables
variable "storage_location" {
  description = "Location for Cloud Storage buckets"
  type        = string
  default     = "US"
}

variable "storage_class" {
  description = "Storage class for Cloud Storage buckets"
  type        = string
  default     = "STANDARD"
}

# Monitoring Variables
variable "notification_email" {
  description = "Email address for notifications"
  type        = string
}

# Security Variables
variable "allowed_source_ranges" {
  description = "Allowed source ranges for firewall rules"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "cors_origins" {
  description = "CORS origins for Cloud Storage"
  type        = list(string)
  default     = ["*"]
}

# Domain Configuration
variable "domain_name" {
  description = "Primary domain name for the application"
  type        = string
  default     = "cloudrun.example.com"
}

variable "subdomain_prefix" {
  description = "Subdomain prefix for environment-specific domains"
  type        = string
  default     = ""
}

variable "enable_cdn" {
  description = "Enable Cloud CDN"
  type        = bool
  default     = true
}

# Labels
variable "labels" {
  description = "A map of labels to apply to resources"
  type        = map(string)
  default = {
    environment = "dev"
    managed-by  = "terraform"
  }
}
