variable "project_id" {
  description = "The Google Cloud project ID"
  type        = string
}

variable "region" {
  description = "The Google Cloud region"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "function_name" {
  description = "Name of the Cloud Function"
  type        = string
}

variable "source_bucket" {
  description = "Cloud Storage bucket containing function source"
  type        = string
}

variable "source_object" {
  description = "Cloud Storage object containing function source"
  type        = string
  default     = "function-source.zip"
}

variable "entry_point" {
  description = "Function entry point"
  type        = string
}

variable "runtime" {
  description = "Function runtime"
  type        = string
  default     = "python39"
}

variable "memory" {
  description = "Memory allocation in MB"
  type        = number
  default     = 256
}

variable "timeout" {
  description = "Function timeout in seconds"
  type        = number
  default     = 60
}

variable "max_instances" {
  description = "Maximum number of instances"
  type        = number
  default     = 10
}

variable "vpc_connector_id" {
  description = "VPC connector ID"
  type        = string
  default     = null
}

variable "environment_vars" {
  description = "Environment variables"
  type        = map(string)
  default     = {}
}

variable "secret_vars" {
  description = "Secret environment variables"
  type        = map(string)
  default     = {}
}

variable "event_trigger" {
  description = "Event trigger configuration"
  type = object({
    event_type = string
    resource   = string
  })
  default = null
}

variable "labels" {
  description = "A map of labels to apply to resources"
  type        = map(string)
  default     = {}
}
