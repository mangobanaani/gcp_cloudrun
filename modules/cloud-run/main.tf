# Service account for Cloud Run services
resource "google_service_account" "cloud_run" {
  for_each = var.services

  account_id   = "${var.environment}-${each.key}-sa"
  display_name = "Cloud Run service account for ${each.key}"
  description  = "Service account for Cloud Run service ${each.key} in ${var.environment}"
}

# IAM binding for service accounts with least privilege
resource "google_project_iam_member" "cloud_run_roles" {
  for_each = {
    for pair in setproduct(keys(var.services), [
      "roles/cloudsql.client",
      "roles/storage.objectViewer",
      "roles/storage.objectCreator",
      "roles/pubsub.publisher",
      "roles/pubsub.subscriber",
      "roles/secretmanager.secretAccessor",
      "roles/monitoring.metricWriter",
      "roles/logging.logWriter",
      "roles/cloudtrace.agent"
      ]) : "${pair[0]}-${pair[1]}" => {
      service = pair[0]
      role    = pair[1]
    }
  }

  project = var.project_id
  role    = each.value.role
  member  = "serviceAccount:${google_service_account.cloud_run[each.value.service].email}"
}

# Cloud Run v2 Services
resource "google_cloud_run_v2_service" "services" {
  for_each = var.services

  name     = "${var.environment}-${each.key}"
  location = var.region
  ingress  = var.ingress

  labels = merge(var.labels, {
    service     = each.key
    environment = var.environment
  })

  template {
    labels = merge(var.labels, {
      service     = each.key
      environment = var.environment
    })

    annotations = {
      "autoscaling.knative.dev/maxScale"         = tostring(each.value.max_instances)
      "autoscaling.knative.dev/minScale"         = tostring(each.value.min_instances)
      "run.googleapis.com/execution-environment" = "gen2"
      "run.googleapis.com/cpu-throttling"        = "false"
    }

    scaling {
      min_instance_count = each.value.min_instances
      max_instance_count = each.value.max_instances
    }

    # VPC configuration
    dynamic "vpc_access" {
      for_each = var.vpc_connector_id != null ? [1] : []
      content {
        connector = var.vpc_connector_id
        egress    = "ALL_TRAFFIC"
      }
    }

    service_account = google_service_account.cloud_run[each.key].email

    containers {
      image = each.value.image

      ports {
        container_port = each.value.port
      }

      resources {
        limits = {
          cpu    = each.value.cpu_limit
          memory = each.value.memory_limit
        }
        cpu_idle          = true
        startup_cpu_boost = false
      }

      # Environment variables
      dynamic "env" {
        for_each = merge(var.environment_vars, each.value.env_vars)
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

      # Cloud SQL instances
      dynamic "volume_mounts" {
        for_each = var.db_connection != null ? [1] : []
        content {
          name       = "cloudsql"
          mount_path = "/cloudsql"
        }
      }
    }

    # Cloud SQL proxy sidecar
    dynamic "volumes" {
      for_each = var.db_connection != null ? [1] : []
      content {
        name = "cloudsql"
        cloud_sql_instance {
          instances = [var.db_connection]
        }
      }
    }

    timeout               = "300s"
    execution_environment = "EXECUTION_ENVIRONMENT_GEN2"
  }

  traffic {
    percent = 100
    type    = "TRAFFIC_TARGET_ALLOCATION_TYPE_LATEST"
  }

  depends_on = [google_service_account.cloud_run]
}

# IAM policy for unauthenticated access (only for services that need it)
resource "google_cloud_run_service_iam_member" "public_access" {
  for_each = {
    for k, v in var.services : k => v if v.allow_unauthenticated
  }

  service  = google_cloud_run_v2_service.services[each.key].name
  location = var.region
  role     = "roles/run.invoker"
  member   = "allUsers"
}
