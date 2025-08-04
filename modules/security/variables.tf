variable "project_id" {
  description = "The Google Cloud project ID"
  type        = string
}

variable "region" {
  description = "The GCP region"
  type        = string
  default     = "us-central1"
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "organization_id" {
  description = "The GCP organization ID for organization-level policies"
  type        = string
  default     = ""
}

variable "organization_domain" {
  description = "The organization domain for user access control"
  type        = string
  default     = "example.com"
}

variable "cicd_service_account_email" {
  description = "Email of the CI/CD service account"
  type        = string
  default     = ""
}

variable "emergency_access_group" {
  description = "Email of the emergency access group for production secrets"
  type        = string
  default     = "security-emergency@example.com"
}

variable "notification_channels" {
  description = "List of notification channels for alerts"
  type        = list(string)
  default     = []
}

variable "audit_logs_bucket" {
  description = "Bucket name for audit logs storage"
  type        = string
  default     = ""
}

variable "workload_identity_pool_name" {
  description = "Name of the workload identity pool"
  type        = string
  default     = ""
}

variable "workload_identity_pool_id" {
  description = "ID of the workload identity pool"
  type        = string
  default     = ""
}

variable "allowed_source_ranges" {
  description = "Allowed source ranges for firewall rules"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "labels" {
  description = "A map of labels to apply to resources"
  type        = map(string)
  default     = {}
}

variable "rate_limit_count" {
  description = "The number of requests to allow in the rate limit interval."
  type        = number
  default     = 100
}

variable "rate_limit_interval_sec" {
  description = "The interval in seconds for the rate limit."
  type        = number
  default     = 60
}

variable "rate_limit_ban_duration_sec" {
  description = "The duration in seconds to ban IPs that exceed the rate limit."
  type        = number
  default     = 600
}

variable "allowed_country_codes" {
  description = "A list of country codes to allow access from."
  type        = list(string)
  default     = []
}

variable "blocked_country_codes" {
  description = "A list of country codes to block access from."
  type        = list(string)
  default     = ["CN", "RU", "KP"]
}
