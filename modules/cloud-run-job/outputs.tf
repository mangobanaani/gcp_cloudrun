output "job_name" {
  description = "Name of the Cloud Run job"
  value       = google_cloud_run_v2_job.job.name
}

output "job_url" {
  description = "URL to execute the Cloud Run job"
  value       = "https://${var.region}-run.googleapis.com/apis/run.googleapis.com/v1/namespaces/${var.project_id}/jobs/${google_cloud_run_v2_job.job.name}"
}

output "service_account_email" {
  description = "Email of the service account"
  value       = google_service_account.cloud_run_job.email
}

output "job_id" {
  description = "ID of the Cloud Run job"
  value       = google_cloud_run_v2_job.job.id
}
