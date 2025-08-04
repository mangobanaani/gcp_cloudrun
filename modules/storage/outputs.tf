output "app_bucket_name" {
  description = "Name of the main application storage bucket"
  value       = google_storage_bucket.app_bucket.name
}

output "app_bucket_url" {
  description = "URL of the main application storage bucket"
  value       = google_storage_bucket.app_bucket.url
}

output "static_assets_bucket_name" {
  description = "Name of the static assets bucket"
  value       = google_storage_bucket.static_assets.name
}

output "static_assets_bucket_url" {
  description = "URL of the static assets bucket"
  value       = google_storage_bucket.static_assets.url
}

output "backup_bucket_name" {
  description = "Name of the backup bucket"
  value       = google_storage_bucket.backup_bucket.name
}

output "functions_bucket_name" {
  description = "Name of the Cloud Functions bucket"
  value       = google_storage_bucket.functions_bucket.name
}

output "terraform_state_bucket_name" {
  description = "Name of the Terraform state bucket"
  value       = google_storage_bucket.terraform_state.name
}

output "storage_kms_key_id" {
  description = "ID of the KMS key for storage encryption"
  value       = google_kms_crypto_key.storage_key.id
}

output "storage_notifications_topic" {
  description = "Name of the Pub/Sub topic for storage notifications"
  value       = google_pubsub_topic.storage_notifications.name
}
