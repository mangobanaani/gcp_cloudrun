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

variable "services" {
  description = "Map of Cloud Run services to create"
  type = map(object({
    image                 = string
    port                  = number
    cpu_limit             = string
    memory_limit          = string
    min_instances         = number
    max_instances         = number
    env_vars              = map(string)
    allow_unauthenticated = bool
  }))
  default = {}
}

variable "vpc_connector_name" {
  description = "VPC connector name for private networking"
  type        = string
  default     = ""
}

variable "vpc_connector_id" {
  description = "VPC connector ID"
  type        = string
  default     = null
}

variable "db_connection" {
  description = "Cloud SQL connection name"
  type        = string
  default     = null
}

variable "environment_vars" {
  description = "Global environment variables to apply to all services"
  type        = map(string)
  default     = {}
}

variable "secret_vars" {
  description = "Global secret environment variables to apply to all services"
  type        = map(string)
  default     = {}
}

variable "labels" {
  description = "A map of labels to apply to resources"
  type        = map(string)
  default     = {}
}

variable "ingress" {
  description = "Ingress settings"
  type        = string
  default     = "INGRESS_TRAFFIC_ALL"
  validation {
    condition = contains([
      "INGRESS_TRAFFIC_ALL",
      "INGRESS_TRAFFIC_INTERNAL_ONLY",
      "INGRESS_TRAFFIC_INTERNAL_LOAD_BALANCER"
    ], var.ingress)
    error_message = "Ingress must be one of: INGRESS_TRAFFIC_ALL, INGRESS_TRAFFIC_INTERNAL_ONLY, INGRESS_TRAFFIC_INTERNAL_LOAD_BALANCER."
  }
}
