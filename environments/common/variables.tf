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

variable "labels" {
  description = "A map of labels to apply to resources"
  type        = map(string)
  default = {
    managed-by = "terraform"
  }
}
