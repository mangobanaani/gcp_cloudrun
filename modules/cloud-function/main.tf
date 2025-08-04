# Local values for consistent naming
locals {
  function_name = "${var.environment}-${var.function_name}"
}

# Service Account for Cloud Function
resource "google_service_account" "function_sa" {
  account_id   = "${local.function_name}-sa"
  display_name = "Cloud Function service account for ${var.function_name}"
  description  = "Service account for Cloud Function ${var.function_name} in ${var.environment}"
}

# IAM roles for the service account
resource "google_project_iam_member" "function_roles" {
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
  member  = "serviceAccount:${google_service_account.function_sa.email}"
}

# Create a dummy source archive if none exists
resource "google_storage_bucket_object" "function_source" {
  name   = var.source_object
  bucket = var.source_bucket
  source = data.archive_file.function_source.output_path

  depends_on = [data.archive_file.function_source]
}

# Create a dummy function source
data "archive_file" "function_source" {
  type        = "zip"
  output_path = "/tmp/${var.function_name}-source.zip"

  source {
    content = templatefile("${path.module}/templates/main.py", {
      function_name = var.entry_point
    })
    filename = "main.py"
  }

  source {
    content  = file("${path.module}/templates/requirements.txt")
    filename = "requirements.txt"
  }
}

# Cloud Function (2nd gen)
resource "google_cloudfunctions2_function" "function" {
  name     = local.function_name
  location = var.region

  labels = var.labels

  build_config {
    runtime     = var.runtime
    entry_point = var.entry_point

    source {
      storage_source {
        bucket = var.source_bucket
        object = google_storage_bucket_object.function_source.name
      }
    }
  }

  service_config {
    max_instance_count = var.max_instances
    min_instance_count = 0

    available_memory = "${var.memory}Mi"
    timeout_seconds  = var.timeout

    service_account_email = google_service_account.function_sa.email

    # Environment variables
    dynamic "environment_variables" {
      for_each = var.environment_vars
      content {
        key   = environment_variables.key
        value = environment_variables.value
      }
    }

    # Secret environment variables
    dynamic "secret_environment_variables" {
      for_each = var.secret_vars
      content {
        key        = secret_environment_variables.key
        project_id = var.project_id
        secret     = secret_environment_variables.value
        version    = "latest"
      }
    }

    # VPC configuration
    dynamic "vpc_connector" {
      for_each = var.vpc_connector_id != null ? [1] : []
      content {
        name = var.vpc_connector_id
      }
    }

    vpc_connector_egress_settings = var.vpc_connector_id != null ? "ALL_TRAFFIC" : null

    ingress_settings = "ALLOW_INTERNAL_ONLY"
  }

  # Event trigger configuration
  dynamic "event_trigger" {
    for_each = var.event_trigger != null ? [1] : []
    content {
      trigger_region = var.region
      event_type     = var.event_trigger.event_type

      pubsub_topic = var.event_trigger.event_type == "google.cloud.pubsub.topic.v1.messagePublished" ? var.event_trigger.resource : null

      retry_policy = "RETRY_POLICY_RETRY"

      service_account_email = google_service_account.function_sa.email
    }
  }

  depends_on = [
    google_storage_bucket_object.function_source,
    google_service_account.function_sa
  ]
}

# IAM binding for function invocation
resource "google_cloudfunctions2_function_iam_member" "invoker" {
  project        = var.project_id
  location       = google_cloudfunctions2_function.function.location
  cloud_function = google_cloudfunctions2_function.function.name
  role           = "roles/cloudfunctions.invoker"
  member         = "serviceAccount:${google_service_account.function_sa.email}"
}

# Monitoring - Function execution errors
resource "google_monitoring_alert_policy" "function_errors" {
  display_name = "${local.function_name} Error Rate Alert"
  combiner     = "OR"
  enabled      = true

  conditions {
    display_name = "Function error rate > 5%"

    condition_threshold {
      filter          = "metric.type=\"cloudfunctions.googleapis.com/function/execution_count\" AND resource.type=\"cloud_function\" AND resource.label.function_name=\"${google_cloudfunctions2_function.function.name}\" AND metric.label.status!=\"ok\""
      duration        = "300s"
      comparison      = "COMPARISON_GT"
      threshold_value = 0.05

      aggregations {
        alignment_period     = "300s"
        per_series_aligner   = "ALIGN_RATE"
        cross_series_reducer = "REDUCE_SUM"
        group_by_fields      = ["resource.label.function_name"]
      }
    }
  }

  notification_channels = [] # Add notification channels as needed

  alert_strategy {
    auto_close = "1800s"
  }
}

# Monitoring - Function execution duration
resource "google_monitoring_alert_policy" "function_duration" {
  display_name = "${local.function_name} Duration Alert"
  combiner     = "OR"
  enabled      = true

  conditions {
    display_name = "Function execution duration > 50s"

    condition_threshold {
      filter          = "metric.type=\"cloudfunctions.googleapis.com/function/execution_times\" AND resource.type=\"cloud_function\" AND resource.label.function_name=\"${google_cloudfunctions2_function.function.name}\""
      duration        = "300s"
      comparison      = "COMPARISON_GT"
      threshold_value = 50000 # 50 seconds in milliseconds

      aggregations {
        alignment_period   = "300s"
        per_series_aligner = "ALIGN_MEAN"
      }
    }
  }

  notification_channels = [] # Add notification channels as needed

  alert_strategy {
    auto_close = "1800s"
  }
}
