# Local values for consistent naming
locals {
  dashboard_name = "${var.environment}-cloudrun-dashboard"
}

# Notification Channel for Email
resource "google_monitoring_notification_channel" "email" {
  display_name = "${var.environment} Email Notifications"
  type         = "email"

  labels = {
    email_address = var.notification_email
  }

  user_labels = var.labels
}

# Notification Channel for Slack (if webhook provided)
resource "google_monitoring_notification_channel" "slack" {
  count = var.slack_webhook_url != null ? 1 : 0

  display_name = "${var.environment} Slack Notifications"
  type         = "slack"

  labels = {
    channel_name = "#alerts"
    url          = var.slack_webhook_url
  }

  user_labels = var.labels
}

# Custom Dashboard
resource "google_monitoring_dashboard" "main" {
  dashboard_json = jsonencode({
    displayName = local.dashboard_name
    mosaicLayout = {
      tiles = [
        # Cloud Run Request Count
        {
          width  = 6
          height = 4
          widget = {
            title = "Cloud Run Request Count"
            xyChart = {
              dataSets = [{
                timeSeriesQuery = {
                  timeSeriesFilter = {
                    filter = "metric.type=\"run.googleapis.com/request_count\" AND resource.type=\"cloud_run_revision\""
                    aggregation = {
                      alignmentPeriod    = "60s"
                      perSeriesAligner   = "ALIGN_RATE"
                      crossSeriesReducer = "REDUCE_SUM"
                      groupByFields      = ["resource.label.service_name"]
                    }
                  }
                }
              }]
              yAxis = {
                label = "Requests/sec"
                scale = "LINEAR"
              }
            }
          }
        },
        # Cloud Run Response Latency
        {
          width  = 6
          height = 4
          xPos   = 6
          widget = {
            title = "Cloud Run Response Latency"
            xyChart = {
              dataSets = [{
                timeSeriesQuery = {
                  timeSeriesFilter = {
                    filter = "metric.type=\"run.googleapis.com/request_latencies\" AND resource.type=\"cloud_run_revision\""
                    aggregation = {
                      alignmentPeriod    = "60s"
                      perSeriesAligner   = "ALIGN_DELTA"
                      crossSeriesReducer = "REDUCE_PERCENTILE_95"
                      groupByFields      = ["resource.label.service_name"]
                    }
                  }
                }
              }]
              yAxis = {
                label = "Latency (ms)"
                scale = "LINEAR"
              }
            }
          }
        },
        # Cloud Run CPU Utilization
        {
          width  = 6
          height = 4
          yPos   = 4
          widget = {
            title = "Cloud Run CPU Utilization"
            xyChart = {
              dataSets = [{
                timeSeriesQuery = {
                  timeSeriesFilter = {
                    filter = "metric.type=\"run.googleapis.com/container/cpu/utilizations\" AND resource.type=\"cloud_run_revision\""
                    aggregation = {
                      alignmentPeriod    = "60s"
                      perSeriesAligner   = "ALIGN_MEAN"
                      crossSeriesReducer = "REDUCE_MEAN"
                      groupByFields      = ["resource.label.service_name"]
                    }
                  }
                }
              }]
              yAxis = {
                label = "CPU Utilization"
                scale = "LINEAR"
              }
            }
          }
        },
        # Cloud Run Memory Utilization
        {
          width  = 6
          height = 4
          xPos   = 6
          yPos   = 4
          widget = {
            title = "Cloud Run Memory Utilization"
            xyChart = {
              dataSets = [{
                timeSeriesQuery = {
                  timeSeriesFilter = {
                    filter = "metric.type=\"run.googleapis.com/container/memory/utilizations\" AND resource.type=\"cloud_run_revision\""
                    aggregation = {
                      alignmentPeriod    = "60s"
                      perSeriesAligner   = "ALIGN_MEAN"
                      crossSeriesReducer = "REDUCE_MEAN"
                      groupByFields      = ["resource.label.service_name"]
                    }
                  }
                }
              }]
              yAxis = {
                label = "Memory Utilization"
                scale = "LINEAR"
              }
            }
          }
        },
        # Database Connections
        {
          width  = 6
          height = 4
          yPos   = 8
          widget = {
            title = "Database Connections"
            xyChart = {
              dataSets = [{
                timeSeriesQuery = {
                  timeSeriesFilter = {
                    filter = "metric.type=\"cloudsql.googleapis.com/database/postgresql/num_backends\" AND resource.type=\"cloudsql_database\""
                    aggregation = {
                      alignmentPeriod  = "60s"
                      perSeriesAligner = "ALIGN_MEAN"
                    }
                  }
                }
              }]
              yAxis = {
                label = "Connections"
                scale = "LINEAR"
              }
            }
          }
        },
        # Error Rate
        {
          width  = 6
          height = 4
          xPos   = 6
          yPos   = 8
          widget = {
            title = "Error Rate"
            xyChart = {
              dataSets = [{
                timeSeriesQuery = {
                  timeSeriesFilter = {
                    filter = "metric.type=\"run.googleapis.com/request_count\" AND resource.type=\"cloud_run_revision\" AND metric.label.response_code_class!=\"2xx\""
                    aggregation = {
                      alignmentPeriod    = "60s"
                      perSeriesAligner   = "ALIGN_RATE"
                      crossSeriesReducer = "REDUCE_SUM"
                      groupByFields      = ["resource.label.service_name"]
                    }
                  }
                }
              }]
              yAxis = {
                label = "Errors/sec"
                scale = "LINEAR"
              }
            }
          }
        }
      ]
    }
  })
}

# SLO for Cloud Run Service Availability
resource "google_monitoring_slo" "service_availability" {
  count = length(var.cloud_run_services)

  service      = google_monitoring_service.cloud_run_service[count.index].name
  display_name = "${var.cloud_run_services[count.index]} Availability SLO"
  slo_id       = "${replace(var.cloud_run_services[count.index], "-", "_")}_availability"

  goal                = 0.99 # 99% availability
  rolling_period_days = 30

  availability_sli {
    good_total_ratio {
      good_service_filter  = "metric.type=\"run.googleapis.com/request_count\" AND resource.type=\"cloud_run_revision\" AND resource.label.service_name=\"${var.cloud_run_services[count.index]}\" AND metric.label.response_code_class=\"2xx\""
      total_service_filter = "metric.type=\"run.googleapis.com/request_count\" AND resource.type=\"cloud_run_revision\" AND resource.label.service_name=\"${var.cloud_run_services[count.index]}\""
    }
  }
}

# SLO for Cloud Run Service Latency
resource "google_monitoring_slo" "service_latency" {
  count = length(var.cloud_run_services)

  service      = google_monitoring_service.cloud_run_service[count.index].name
  display_name = "${var.cloud_run_services[count.index]} Latency SLO"
  slo_id       = "${replace(var.cloud_run_services[count.index], "-", "_")}_latency"

  goal                = 0.95 # 95% of requests under threshold
  rolling_period_days = 30

  latency_sli {
    good_total_ratio {
      good_service_filter  = "metric.type=\"run.googleapis.com/request_latencies\" AND resource.type=\"cloud_run_revision\" AND resource.label.service_name=\"${var.cloud_run_services[count.index]}\""
      total_service_filter = "metric.type=\"run.googleapis.com/request_latencies\" AND resource.type=\"cloud_run_revision\" AND resource.label.service_name=\"${var.cloud_run_services[count.index]}\""
      threshold = {
        value = "500ms"
      }
    }
  }
}

# Monitoring Service for Cloud Run
resource "google_monitoring_service" "cloud_run_service" {
  count = length(var.cloud_run_services)

  service_id   = replace(var.cloud_run_services[count.index], "-", "_")
  display_name = var.cloud_run_services[count.index]

  user_labels = var.labels
}

# Alert Policy for High Error Rate
resource "google_monitoring_alert_policy" "high_error_rate" {
  display_name = "${var.environment} High Error Rate"
  combiner     = "OR"
  enabled      = true

  conditions {
    display_name = "High error rate > 5%"

    condition_threshold {
      filter          = "metric.type=\"run.googleapis.com/request_count\" AND resource.type=\"cloud_run_revision\" AND metric.label.response_code_class!=\"2xx\""
      duration        = "300s"
      comparison      = "COMPARISON_GT"
      threshold_value = 0.05

      aggregations {
        alignment_period     = "300s"
        per_series_aligner   = "ALIGN_RATE"
        cross_series_reducer = "REDUCE_SUM"
        group_by_fields      = ["resource.label.service_name"]
      }
    }
  }

  notification_channels = concat(
    [google_monitoring_notification_channel.email.name],
    var.slack_webhook_url != null ? [google_monitoring_notification_channel.slack[0].name] : []
  )

  alert_strategy {
    auto_close = "1800s"
  }

  documentation {
    content = "High error rate detected in Cloud Run services. Check service logs and health."
  }
}

# Alert Policy for High Latency
resource "google_monitoring_alert_policy" "high_latency" {
  display_name = "${var.environment} High Latency"
  combiner     = "OR"
  enabled      = true

  conditions {
    display_name = "95th percentile latency > 2s"

    condition_threshold {
      filter          = "metric.type=\"run.googleapis.com/request_latencies\" AND resource.type=\"cloud_run_revision\""
      duration        = "300s"
      comparison      = "COMPARISON_GT"
      threshold_value = 2000 # 2 seconds in milliseconds

      aggregations {
        alignment_period     = "300s"
        per_series_aligner   = "ALIGN_DELTA"
        cross_series_reducer = "REDUCE_PERCENTILE_95"
        group_by_fields      = ["resource.label.service_name"]
      }
    }
  }

  notification_channels = concat(
    [google_monitoring_notification_channel.email.name],
    var.slack_webhook_url != null ? [google_monitoring_notification_channel.slack[0].name] : []
  )

  alert_strategy {
    auto_close = "1800s"
  }

  documentation {
    content = "High latency detected in Cloud Run services. Check resource allocation and dependencies."
  }
}

# Alert Policy for Database High CPU
resource "google_monitoring_alert_policy" "database_high_cpu" {
  count = var.database_instance != null ? 1 : 0

  display_name = "${var.environment} Database High CPU"
  combiner     = "OR"
  enabled      = true

  conditions {
    display_name = "Database CPU > 80%"

    condition_threshold {
      filter          = "metric.type=\"cloudsql.googleapis.com/database/cpu/utilization\" AND resource.type=\"cloudsql_database\" AND resource.label.database_id=\"${var.project_id}:${var.database_instance}\""
      duration        = "300s"
      comparison      = "COMPARISON_GT"
      threshold_value = 0.8

      aggregations {
        alignment_period   = "300s"
        per_series_aligner = "ALIGN_MEAN"
      }
    }
  }

  notification_channels = concat(
    [google_monitoring_notification_channel.email.name],
    var.slack_webhook_url != null ? [google_monitoring_notification_channel.slack[0].name] : []
  )

  alert_strategy {
    auto_close = "1800s"
  }

  documentation {
    content = "Database CPU utilization is high. Consider scaling up the instance or optimizing queries."
  }
}

# Alert Policy for Low Service Availability (SLO burn)
resource "google_monitoring_alert_policy" "slo_burn" {
  count = length(var.cloud_run_services)

  display_name = "${var.cloud_run_services[count.index]} SLO Burn Rate"
  combiner     = "OR"
  enabled      = true

  conditions {
    display_name = "Fast burn rate"

    condition_threshold {
      filter          = "select_slo_burn_rate(\"${google_monitoring_slo.service_availability[count.index].name}\", \"600s\")"
      duration        = "120s"
      comparison      = "COMPARISON_GT"
      threshold_value = 14.4 # Will exhaust error budget in 1 day

      aggregations {
        alignment_period   = "60s"
        per_series_aligner = "ALIGN_MEAN"
      }
    }
  }

  conditions {
    display_name = "Slow burn rate"

    condition_threshold {
      filter          = "select_slo_burn_rate(\"${google_monitoring_slo.service_availability[count.index].name}\", \"3600s\")"
      duration        = "600s"
      comparison      = "COMPARISON_GT"
      threshold_value = 6 # Will exhaust error budget in 5 days

      aggregations {
        alignment_period   = "60s"
        per_series_aligner = "ALIGN_MEAN"
      }
    }
  }

  notification_channels = concat(
    [google_monitoring_notification_channel.email.name],
    var.slack_webhook_url != null ? [google_monitoring_notification_channel.slack[0].name] : []
  )

  alert_strategy {
    auto_close = "1800s"
  }

  documentation {
    content = "SLO error budget is burning too fast. Check service health and error rates."
  }
}

# Log-based metric for application errors
resource "google_logging_metric" "application_errors" {
  name   = "${var.environment}_application_errors"
  filter = "resource.type=\"cloud_run_revision\" AND severity>=ERROR"

  metric_descriptor {
    metric_kind  = "GAUGE"
    value_type   = "INT64"
    unit         = "1"
    display_name = "Application Errors"
  }

  label_extractors = {
    service_name = "EXTRACT(resource.labels.service_name)"
  }
}

# Alert on application errors
resource "google_monitoring_alert_policy" "application_errors" {
  display_name = "${var.environment} Application Errors"
  combiner     = "OR"
  enabled      = true

  conditions {
    display_name = "Application error rate > 10/min"

    condition_threshold {
      filter          = "metric.type=\"logging.googleapis.com/user/${google_logging_metric.application_errors.name}\" AND resource.type=\"cloud_run_revision\""
      duration        = "300s"
      comparison      = "COMPARISON_GT"
      threshold_value = 10

      aggregations {
        alignment_period     = "60s"
        per_series_aligner   = "ALIGN_RATE"
        cross_series_reducer = "REDUCE_SUM"
      }
    }
  }

  notification_channels = concat(
    [google_monitoring_notification_channel.email.name],
    var.slack_webhook_url != null ? [google_monitoring_notification_channel.slack[0].name] : []
  )

  alert_strategy {
    auto_close = "1800s"
  }

  documentation {
    content = "High rate of application errors detected. Check application logs for details."
  }
}

# Budget alert (cost monitoring)
resource "google_billing_budget" "budget" {
  count = var.environment == "prod" ? 1 : 0

  billing_account = data.google_billing_account.account.id
  display_name    = "${var.environment} Budget Alert"

  budget_filter {
    projects = ["projects/${var.project_id}"]
  }

  amount {
    specified_amount {
      currency_code = "USD"
      units         = var.environment == "prod" ? "1000" : "100" # $1000 for prod, $100 for others
    }
  }

  threshold_rules {
    threshold_percent = 0.5 # 50%
    spend_basis       = "CURRENT_SPEND"
  }

  threshold_rules {
    threshold_percent = 0.8 # 80%
    spend_basis       = "CURRENT_SPEND"
  }

  threshold_rules {
    threshold_percent = 1.0 # 100%
    spend_basis       = "CURRENT_SPEND"
  }

  all_updates_rule {
    monitoring_notification_channels = [
      google_monitoring_notification_channel.email.name
    ]
    disable_default_iam_recipients = false
  }
}

# Data source for billing account
data "google_billing_account" "account" {
  billing_account = "your-billing-account-id" # Replace with actual billing account ID
}
