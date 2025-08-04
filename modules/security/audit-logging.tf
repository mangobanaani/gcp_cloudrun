# Comprehensive audit logging for IAM changes and security events
# This file implements extensive logging and monitoring for security-related activities

# Data Access Audit Configuration
resource "google_project_iam_audit_config" "iam_audit" {
  project = var.project_id
  service = "iam.googleapis.com"

  audit_log_config {
    log_type = "ADMIN_READ"
  }
  audit_log_config {
    log_type = "DATA_READ"
  }
  audit_log_config {
    log_type = "DATA_WRITE"
  }
}

# Secret Manager Audit Configuration
resource "google_project_iam_audit_config" "secretmanager_audit" {
  project = var.project_id
  service = "secretmanager.googleapis.com"

  audit_log_config {
    log_type = "ADMIN_READ"
  }
  audit_log_config {
    log_type = "DATA_READ"
  }
  audit_log_config {
    log_type = "DATA_WRITE"
  }
}

# Cloud Storage Audit Configuration
resource "google_project_iam_audit_config" "storage_audit" {
  project = var.project_id
  service = "storage.googleapis.com"

  audit_log_config {
    log_type = "ADMIN_READ"
  }
  audit_log_config {
    log_type = "DATA_READ"
    exempted_members = [
      "serviceAccount:${var.cicd_service_account_email}",
      "allUsers" # For public static assets
    ]
  }
  audit_log_config {
    log_type = "DATA_WRITE"
  }
}

# Cloud Run Audit Configuration
resource "google_project_iam_audit_config" "cloudrun_audit" {
  project = var.project_id
  service = "run.googleapis.com"

  audit_log_config {
    log_type = "ADMIN_READ"
  }
  audit_log_config {
    log_type = "DATA_READ"
  }
  audit_log_config {
    log_type = "DATA_WRITE"
  }
}

# Dedicated security logs bucket with enhanced protection
resource "google_storage_bucket" "security_audit_logs" {
  name          = "${var.project_id}-security-audit-logs"
  location      = var.region
  storage_class = "STANDARD"

  # Enable object versioning for tamper protection
  versioning {
    enabled = true
  }

  # Retention policy to prevent deletion
  retention_policy {
    retention_period = 2592000 # 30 days minimum
    is_locked        = true
  }

  # Lifecycle management for long-term storage
  lifecycle_rule {
    condition {
      age = 90
    }
    action {
      type          = "SetStorageClass"
      storage_class = "NEARLINE"
    }
  }

  lifecycle_rule {
    condition {
      age = 365
    }
    action {
      type          = "SetStorageClass"
      storage_class = "COLDLINE"
    }
  }

  lifecycle_rule {
    condition {
      age = 2555 # 7 years
    }
    action {
      type          = "SetStorageClass"
      storage_class = "ARCHIVE"
    }
  }

  # Enable uniform bucket-level access
  uniform_bucket_level_access = true

  # Enable public access prevention
  public_access_prevention = "enforced"

  # Security labels
  labels = {
    security_classification = "confidential"
    data_type               = "audit_logs"
    retention_period        = "7_years"
    environment             = "security"
  }
}

# Log sink for IAM policy changes
resource "google_logging_project_sink" "iam_policy_changes" {
  name        = "iam-policy-changes-sink"
  destination = "storage.googleapis.com/${google_storage_bucket.security_audit_logs.name}/iam-policy"

  filter = <<-EOF
    protoPayload.serviceName="cloudresourcemanager.googleapis.com" AND
    (protoPayload.methodName="SetIamPolicy" OR
     protoPayload.methodName="google.iam.admin.v1.SetIamPolicy" OR
     protoPayload.methodName="google.iam.v1.IAMPolicy.SetIamPolicy" OR
     protoPayload.methodName="google.cloud.resourcemanager.v1.Projects.SetIamPolicy")
  EOF

  unique_writer_identity = true

  bigquery_options {
    use_partitioned_tables = true
  }
}

# Log sink for service account changes
resource "google_logging_project_sink" "service_account_changes" {
  name        = "service-account-changes-sink"
  destination = "storage.googleapis.com/${google_storage_bucket.security_audit_logs.name}/service-accounts"

  filter = <<-EOF
    protoPayload.serviceName="iam.googleapis.com" AND
    (protoPayload.methodName="google.iam.admin.v1.CreateServiceAccount" OR
     protoPayload.methodName="google.iam.admin.v1.DeleteServiceAccount" OR
     protoPayload.methodName="google.iam.admin.v1.UpdateServiceAccount" OR
     protoPayload.methodName="google.iam.admin.v1.CreateServiceAccountKey" OR
     protoPayload.methodName="google.iam.admin.v1.DeleteServiceAccountKey")
  EOF

  unique_writer_identity = true
}

# Log sink for Workload Identity Federation changes
resource "google_logging_project_sink" "wif_changes" {
  name        = "workload-identity-changes-sink"
  destination = "storage.googleapis.com/${google_storage_bucket.security_audit_logs.name}/workload-identity"

  filter = <<-EOF
    protoPayload.serviceName="iam.googleapis.com" AND
    protoPayload.resourceName=~"projects/*/locations/global/workloadIdentityPools/.*" AND
    (protoPayload.methodName="google.iam.v1.WorkloadIdentityPools.CreateWorkloadIdentityPool" OR
     protoPayload.methodName="google.iam.v1.WorkloadIdentityPools.DeleteWorkloadIdentityPool" OR
     protoPayload.methodName="google.iam.v1.WorkloadIdentityPools.UpdateWorkloadIdentityPool" OR
     protoPayload.methodName="google.iam.v1.WorkloadIdentityPools.CreateWorkloadIdentityPoolProvider" OR
     protoPayload.methodName="google.iam.v1.WorkloadIdentityPools.DeleteWorkloadIdentityPoolProvider" OR
     protoPayload.methodName="google.iam.v1.WorkloadIdentityPools.UpdateWorkloadIdentityPoolProvider")
  EOF

  unique_writer_identity = true
}

# Log sink for authentication events
resource "google_logging_project_sink" "auth_events" {
  name        = "authentication-events-sink"
  destination = "storage.googleapis.com/${google_storage_bucket.security_audit_logs.name}/authentication"

  filter = <<-EOF
    protoPayload.authenticationInfo.principalEmail!="" AND
    (severity="ERROR" OR severity="WARNING" OR
     protoPayload.methodName="google.iam.credentials.v1.GenerateAccessToken" OR
     protoPayload.methodName="google.iam.credentials.v1.GenerateIdToken")
  EOF

  unique_writer_identity = true
}

# BigQuery dataset for security analytics
resource "google_bigquery_dataset" "security_analytics" {
  dataset_id    = "security_analytics"
  friendly_name = "Security Analytics Dataset"
  description   = "Dataset for security event analysis and reporting"
  location      = var.region

  # Access control
  access {
    role          = "OWNER"
    user_by_email = "security-team@${var.organization_domain}"
  }

  access {
    role          = "READER"
    special_group = "projectReaders"
  }

  # Default table expiration (7 years)
  default_table_expiration_ms = 220898400000

  labels = {
    classification = "confidential"
    purpose        = "security_analytics"
  }
}

# BigQuery log sink for structured analysis
resource "google_logging_project_sink" "security_analytics_bq" {
  name        = "security-analytics-bigquery-sink"
  destination = "bigquery.googleapis.com/projects/${var.project_id}/datasets/${google_bigquery_dataset.security_analytics.dataset_id}"

  filter = <<-EOF
    protoPayload.serviceName=("iam.googleapis.com" OR 
                             "cloudresourcemanager.googleapis.com" OR 
                             "secretmanager.googleapis.com" OR 
                             "storage.googleapis.com" OR 
                             "run.googleapis.com") AND
    (severity="ERROR" OR severity="WARNING" OR
     protoPayload.methodName=~".*Policy.*" OR
     protoPayload.methodName=~".*ServiceAccount.*" OR
     protoPayload.methodName=~".*WorkloadIdentity.*" OR
     protoPayload.methodName=~".*Secret.*")
  EOF

  unique_writer_identity = true

  bigquery_options {
    use_partitioned_tables = true
  }
}

# Monitoring alerts for critical IAM changes
resource "google_monitoring_alert_policy" "critical_iam_changes" {
  display_name = "Critical IAM Policy Changes"
  combiner     = "OR"

  conditions {
    display_name = "IAM policy modifications"

    condition_threshold {
      filter = <<-EOF
        resource.type="project" AND
        protoPayload.serviceName="cloudresourcemanager.googleapis.com" AND
        protoPayload.methodName="SetIamPolicy" AND
        protoPayload.authenticationInfo.principalEmail!~".*@${var.project_id}.iam.gserviceaccount.com"
      EOF

      comparison      = "COMPARISON_GT"
      threshold_value = 0
      duration        = "60s"

      aggregations {
        alignment_period   = "60s"
        per_series_aligner = "ALIGN_COUNT"
      }
    }
  }

  alert_strategy {
    auto_close = "86400s"
    notification_rate_limit {
      period = "300s" # 5 minutes
    }
  }

  notification_channels = var.notification_channels

  documentation {
    content = <<-EOF
      Critical IAM policy changes detected outside of normal service account operations.
      This may indicate unauthorized access or misconfiguration.
      
      Investigation steps:
      1. Check the principal email in the alert
      2. Verify if the change was authorized
      3. Review the specific policy changes made
      4. Check for any related authentication anomalies
      
      Runbook: https://your-org.com/runbooks/iam-policy-changes
    EOF
  }
}

# Alert for service account key creation (potential security risk)
resource "google_monitoring_alert_policy" "service_account_key_creation" {
  display_name = "Service Account Key Creation"
  combiner     = "OR"

  conditions {
    display_name = "New service account keys created"

    condition_threshold {
      filter = <<-EOF
        resource.type="service_account" AND
        protoPayload.serviceName="iam.googleapis.com" AND
        protoPayload.methodName="google.iam.admin.v1.CreateServiceAccountKey"
      EOF

      comparison      = "COMPARISON_GT"
      threshold_value = 0
      duration        = "60s"

      aggregations {
        alignment_period   = "60s"
        per_series_aligner = "ALIGN_COUNT"
      }
    }
  }

  alert_strategy {
    auto_close = "86400s"
  }

  notification_channels = var.notification_channels

  documentation {
    content = <<-EOF
      Service account key creation detected. This is a potential security risk as keys
      can be exfiltrated and used for unauthorized access.
      
      Preferred alternatives:
      - Use Workload Identity Federation
      - Use IAM service account impersonation
      - Use short-lived tokens
      
      If keys are necessary, ensure they are properly secured and rotated regularly.
    EOF
  }
}

# Alert for failed authentication attempts
resource "google_monitoring_alert_policy" "auth_failures" {
  display_name = "Authentication Failures"
  combiner     = "OR"

  conditions {
    display_name = "High rate of authentication failures"

    condition_threshold {
      filter = <<-EOF
        resource.type="project" AND
        severity="ERROR" AND
        protoPayload.status.code=(7 OR 16) AND
        protoPayload.serviceName=("iam.googleapis.com" OR "iamcredentials.googleapis.com")
      EOF

      comparison      = "COMPARISON_GT"
      threshold_value = 10
      duration        = "300s"

      aggregations {
        alignment_period     = "60s"
        per_series_aligner   = "ALIGN_RATE"
        cross_series_reducer = "REDUCE_SUM"
      }
    }
  }

  alert_strategy {
    auto_close = "1800s" # 30 minutes
  }

  notification_channels = var.notification_channels

  documentation {
    content = <<-EOF
      High rate of authentication failures detected. This may indicate:
      - Brute force attack attempts
      - Misconfigured service accounts
      - Expired or invalid credentials
      
      Investigate the source of failures and take appropriate action.
    EOF
  }
}

# Security dashboard configuration
resource "google_monitoring_dashboard" "security_dashboard" {
  dashboard_json = jsonencode({
    displayName = "Security Monitoring Dashboard"
    mosaicLayout = {
      tiles = [
        {
          width  = 6
          height = 4
          widget = {
            title = "IAM Policy Changes"
            xyChart = {
              dataSets = [{
                timeSeriesQuery = {
                  timeSeriesFilter = {
                    filter = "resource.type=\"project\" AND protoPayload.serviceName=\"cloudresourcemanager.googleapis.com\" AND protoPayload.methodName=\"SetIamPolicy\""
                    aggregation = {
                      alignmentPeriod  = "60s"
                      perSeriesAligner = "ALIGN_COUNT"
                    }
                  }
                }
              }]
              timeshiftDuration = "0s"
              yAxis = {
                label = "Policy Changes"
                scale = "LINEAR"
              }
            }
          }
        },
        {
          width  = 6
          height = 4
          xPos   = 6
          widget = {
            title = "Service Account Activities"
            xyChart = {
              dataSets = [{
                timeSeriesQuery = {
                  timeSeriesFilter = {
                    filter = "resource.type=\"service_account\" AND protoPayload.serviceName=\"iam.googleapis.com\""
                    aggregation = {
                      alignmentPeriod    = "60s"
                      perSeriesAligner   = "ALIGN_COUNT"
                      crossSeriesReducer = "REDUCE_SUM"
                      groupByFields      = ["protoPayload.methodName"]
                    }
                  }
                }
              }]
            }
          }
        },
        {
          width  = 12
          height = 4
          yPos   = 4
          widget = {
            title = "Authentication Events"
            xyChart = {
              dataSets = [{
                timeSeriesQuery = {
                  timeSeriesFilter = {
                    filter = "protoPayload.authenticationInfo.principalEmail!=\"\" AND (severity=\"ERROR\" OR severity=\"WARNING\")"
                    aggregation = {
                      alignmentPeriod    = "300s"
                      perSeriesAligner   = "ALIGN_COUNT"
                      crossSeriesReducer = "REDUCE_SUM"
                      groupByFields      = ["severity"]
                    }
                  }
                }
              }]
            }
          }
        }
      ]
    }
  })
}

# Grant appropriate permissions to log sink service accounts
resource "google_storage_bucket_iam_member" "log_sink_writer" {
  for_each = toset([
    google_logging_project_sink.iam_policy_changes.writer_identity,
    google_logging_project_sink.service_account_changes.writer_identity,
    google_logging_project_sink.wif_changes.writer_identity,
    google_logging_project_sink.auth_events.writer_identity
  ])

  bucket = google_storage_bucket.security_audit_logs.name
  role   = "roles/storage.objectCreator"
  member = each.key
}

# Grant BigQuery data editor role to the BigQuery sink
resource "google_bigquery_dataset_iam_member" "bq_sink_writer" {
  dataset_id = google_bigquery_dataset.security_analytics.dataset_id
  role       = "roles/bigquery.dataEditor"
  member     = google_logging_project_sink.security_analytics_bq.writer_identity
}

# Output important security monitoring resources
output "security_audit_logs_bucket" {
  description = "Security audit logs storage bucket"
  value       = google_storage_bucket.security_audit_logs.name
}

output "security_analytics_dataset" {
  description = "BigQuery dataset for security analytics"
  value       = google_bigquery_dataset.security_analytics.dataset_id
}

output "security_dashboard_url" {
  description = "URL to the security monitoring dashboard"
  value       = "https://console.cloud.google.com/monitoring/dashboards/custom/${google_monitoring_dashboard.security_dashboard.id}?project=${var.project_id}"
}
