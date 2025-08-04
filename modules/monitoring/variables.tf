variable "project_id" {
  description = "The Google Cloud project ID"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "notification_email" {
  description = "Email address for notifications"
  type        = string
}

variable "cloud_run_services" {
  description = "List of Cloud Run service names to monitor"
  type        = list(string)
  default     = []
}

variable "cloud_run_jobs" {
  description = "List of Cloud Run job names to monitor"
  type        = list(string)
  default     = []
}

variable "cloud_functions" {
  description = "List of Cloud Function names to monitor"
  type        = list(string)
  default     = []
}

variable "database_instance" {
  description = "Cloud SQL instance name to monitor"
  type        = string
  default     = null
}

variable "slack_webhook_url" {
  description = "Slack webhook URL for notifications"
  type        = string
  default     = null
  sensitive   = true
}

variable "labels" {
  description = "A map of labels to apply to resources"
  type        = map(string)
  default     = {}
}
