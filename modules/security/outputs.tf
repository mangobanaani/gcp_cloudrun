output "security_policy_id" {
  description = "ID of the Cloud Armor security policy"
  value       = google_compute_security_policy.security_policy.id
}

output "security_policy_self_link" {
  description = "Self link of the Cloud Armor security policy"
  value       = google_compute_security_policy.security_policy.self_link
}

output "edge_security_policy_id" {
  description = "ID of the edge security policy"
  value       = google_compute_security_policy.edge_security_policy.id
}

output "security_service_account_email" {
  description = "Email of the security service account"
  value       = google_service_account.security_sa.email
}

output "security_logs_bucket" {
  description = "Name of the security logs bucket"
  value       = google_storage_bucket.security_logs.name
}

output "binary_authorization_policy_name" {
  description = "Name of the Binary Authorization policy"
  value       = google_binary_authorization_policy.policy.id
}

# Environment-specific service account outputs
output "environment_service_accounts" {
  description = "Map of environment service accounts"
  value = {
    for env, sa in google_service_account.environment_sa : env => {
      email      = sa.email
      name       = sa.name
      account_id = sa.account_id
    }
  }
}

output "attestor_name" {
  description = "Name of the Binary Authorization attestor"
  value       = google_binary_authorization_attestor.attestor.name
}
