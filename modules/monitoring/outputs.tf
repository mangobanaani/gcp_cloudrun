output "dashboard_url" {
  description = "URL of the monitoring dashboard"
  value       = "https://console.cloud.google.com/monitoring/dashboards/custom/${google_monitoring_dashboard.main.id}?project=${var.project_id}"
}

output "email_notification_channel" {
  description = "Name of the email notification channel"
  value       = google_monitoring_notification_channel.email.name
}

output "slack_notification_channel" {
  description = "Name of the slack notification channel (if configured)"
  value       = var.slack_webhook_url != null ? google_monitoring_notification_channel.slack[0].name : null
}

output "slo_names" {
  description = "Names of the SLOs created"
  value = {
    availability = [for slo in google_monitoring_slo.service_availability : slo.name]
    latency      = [for slo in google_monitoring_slo.service_latency : slo.name]
  }
}

output "log_metric_name" {
  description = "Name of the application errors log metric"
  value       = google_logging_metric.application_errors.name
}
