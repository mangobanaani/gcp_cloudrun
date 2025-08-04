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

variable "job_name" {
  description = "Name of the Cloud Run job"
  type        = string
}

variable "image_url" {
  description = "Container image URL"
  type        = string
}

variable "cpu" {
  description = "CPU allocation"
  type        = string
  default     = "1000m"
}

variable "memory" {
  description = "Memory allocation"
  type        = string
  default     = "512Mi"
}

variable "task_count" {
  description = "Number of tasks to run"
  type        = number
  default     = 1
}

variable "parallelism" {
  description = "Number of tasks to run in parallel"
  type        = number
  default     = 1
}

variable "task_timeout" {
  description = "Task timeout in seconds"
  type        = string
  default     = "3600s"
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

variable "labels" {
  description = "A map of labels to apply to resources"
  type        = map(string)
  default     = {}
}
