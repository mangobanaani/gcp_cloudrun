output "artifact_registry_url" {
  description = "URL of the Artifact Registry repository"
  value       = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.container_repo.repository_id}"
}

output "function_registry_url" {
  description = "URL of the Function Artifact Registry repository"
  value       = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.function_repo.repository_id}"
}

output "dns_zone_name" {
  description = "Name of the DNS managed zone"
  value       = google_dns_managed_zone.main.name
}

output "dns_zone_dns_name" {
  description = "DNS name of the managed zone"
  value       = google_dns_managed_zone.main.dns_name
}

output "workload_identity_pool_id" {
  description = "ID of the Workload Identity Pool"
  value       = google_iam_workload_identity_pool.cicd.workload_identity_pool_id
}

output "workload_identity_provider_name" {
  description = "Name of the Workload Identity Provider"
  value       = google_iam_workload_identity_pool_provider.github.name
}

output "cicd_service_account_email" {
  description = "Email of the CI/CD service account"
  value       = google_service_account.cicd.email
}
