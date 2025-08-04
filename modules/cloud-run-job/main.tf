# Local values for consistent naming
locals {
  job_name = "${var.environment}-cloudrun-${var.job_name}-job"
}

# Service Account for Cloud Run Job
resource "google_service_account" "cloud_run_job" {
  account_id   = "${local.job_name}-sa"
  display_name = "Cloud Run job service account for ${var.job_name}"
  description  = "Service account for Cloud Run job ${var.job_name} in ${var.environment}"
}

# IAM roles for the service account
resource "google_project_iam_member" "cloud_run_job_roles" {
  for_each = toset([
    "roles/cloudsql.client",
    "roles/storage.objectViewer",
    "roles/storage.objectCreator",
    "roles/pubsub.publisher",
    "roles/pubsub.subscriber",
    "roles/secretmanager.secretAccessor",
    "roles/monitoring.metricWriter",
    "roles/logging.logWriter",
    "roles/cloudtrace.agent"
  ])

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.cloud_run_job.email}"
}

# Cloud Run Job
resource "google_cloud_run_v2_job" "job" {
  name     = local.job_name
  location = var.region

  labels = var.labels

  template {
    labels = var.labels

    task_count   = var.task_count
    parallelism  = var.parallelism
    task_timeout = "${var.task_timeout}s"

    template {
      # VPC configuration
      dynamic "vpc_access" {
        for_each = var.vpc_connector_id != null ? [1] : []
        content {
          connector = var.vpc_connector_id
          egress    = "ALL_TRAFFIC"
        }
      }

      service_account = google_service_account.cloud_run_job.email

      containers {
        image = var.image_url

        # Resource allocation
        resources {
          limits = {
            cpu    = var.cpu
            memory = var.memory
          }
        }

        # Environment variables
        dynamic "env" {
          for_each = var.environment_vars
          content {
            name  = env.key
            value = env.value
          }
        }

        # Secret environment variables
        dynamic "env" {
          for_each = var.secret_vars
          content {
            name = env.key
            value_source {
              secret_key_ref {
                secret  = env.value
                version = "latest"
              }
            }
          }
        }
      }
    }
  }

  depends_on = [google_service_account.cloud_run_job]
}

# IAM binding for job execution
resource "google_cloud_run_service_iam_member" "job_invoker" {
  location = google_cloud_run_v2_job.job.location
  project  = var.project_id
  service  = google_cloud_run_v2_job.job.name
  role     = "roles/run.invoker"
  member   = "serviceAccount:${google_service_account.cloud_run_job.email}"
}
