output "service_names" {
  description = "Names of the Cloud Run services"
  value       = { for k, v in google_cloud_run_v2_service.services : k => v.name }
}

output "service_urls" {
  description = "URLs of the Cloud Run services"
  value       = { for k, v in google_cloud_run_v2_service.services : k => v.uri }
}

output "service_account_emails" {
  description = "Emails of the service accounts"
  value       = { for k, v in google_service_account.cloud_run : k => v.email }
}

output "service_ids" {
  description = "IDs of the Cloud Run services"
  value       = { for k, v in google_cloud_run_v2_service.services : k => v.id }
}

output "custom_domain" {
  description = "Custom domain for the service"
  value       = null # Domain mapping not implemented yet
}
