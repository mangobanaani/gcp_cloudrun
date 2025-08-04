output "web_service_url" {
  description = "URL of the web service"
  value       = module.cloud_run_services.service_urls["web"]
}

output "api_service_url" {
  description = "URL of the API service"
  value       = module.cloud_run_services.service_urls["api"]
}

output "cloud_run_service_urls" {
  description = "URLs of all Cloud Run services"
  value       = module.cloud_run_services.service_urls
}

output "database_connection_name" {
  description = "Cloud SQL connection name"
  value       = module.database.connection_name
}

output "storage_bucket_name" {
  description = "Main storage bucket name"
  value       = module.storage.app_bucket_name
}

output "pubsub_topic_name" {
  description = "Main Pub/Sub topic name"
  value       = module.pubsub.main_topic_name
}

output "vpc_id" {
  description = "VPC network ID"
  value       = module.networking.vpc_id
}

output "load_balancer_ip" {
  description = "Load balancer IP address"
  value       = module.networking.load_balancer_ip
  sensitive   = false
}

output "domain_name" {
  description = "Configured domain name"
  value       = module.networking.domain_name
}

output "ssl_policy_id" {
  description = "SSL policy ID for TLS 1.2+ enforcement"
  value       = module.networking.ssl_policy_id
}

output "application_urls" {
  description = "Application URLs"
  value = {
    web_service  = "https://${module.networking.domain_name}"
    api_service  = "https://${module.networking.domain_name}/api"
    health_check = "https://${module.networking.domain_name}/health"
  }
}
