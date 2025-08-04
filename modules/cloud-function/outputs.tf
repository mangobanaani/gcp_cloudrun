output "function_name" {
  description = "Name of the Cloud Function"
  value       = google_cloudfunctions2_function.function.name
}

output "function_url" {
  description = "URL of the Cloud Function"
  value       = google_cloudfunctions2_function.function.service_config[0].uri
}

output "service_account_email" {
  description = "Email of the service account"
  value       = google_service_account.function_sa.email
}

output "function_id" {
  description = "ID of the Cloud Function"
  value       = google_cloudfunctions2_function.function.id
}
