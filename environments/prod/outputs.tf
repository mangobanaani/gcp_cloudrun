output "load_balancer_ip" {
  description = "The IP address of the load balancer"
  value       = module.networking.load_balancer_ip
}

output "domain_name" {
  description = "The domain name for the application"
  value       = var.domain_name
}

output "cloud_run_urls" {
  description = "URLs of the deployed Cloud Run services"
  value       = module.cloud_run.service_urls
}

output "database_connection" {
  description = "Database connection information"
  value = {
    instance_name = module.database.instance_name
    ip_address    = module.database.private_ip_address
  }
  sensitive = true
}

output "storage_buckets" {
  description = "Created storage buckets"
  value       = module.storage.bucket_names
}

output "vpc_network" {
  description = "VPC network information"
  value = {
    network_name = module.networking.vpc_network_name
    subnet_names = module.networking.subnet_names
  }
}

output "security_policy" {
  description = "Security policy information"
  value = {
    policy_name = module.security.security_policy_name
  }
}

output "monitoring_dashboards" {
  description = "Monitoring dashboard URLs"
  value       = module.monitoring.dashboard_urls
}
