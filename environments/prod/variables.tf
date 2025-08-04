variable "project_id" {
  description = "The Google Cloud project ID"
  type        = string
}

variable "region" {
  description = "The Google Cloud region"
  type        = string
  default     = "us-central1"
}

variable "domain_name" {
  description = "The domain name for the application"
  type        = string
}

variable "notification_email" {
  description = "Email address for notifications"
  type        = string
}
