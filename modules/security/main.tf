# Local values for consistent naming
locals {
  policy_name = "${var.environment}-cloudrun-security-policy"
}

# Cloud Armor Security Policy
resource "google_compute_security_policy" "security_policy" {
  name        = local.policy_name
  description = "Cloud Armor security policy for ${var.environment} environment"

  # Default rule - allow all
  rule {
    action   = "allow"
    priority = "2147483647"
    match {
      versioned_expr = "SRC_IPS_V1"
      config {
        src_ip_ranges = ["*"]
      }
    }
    description = "Default allow rule"
  }

  # Block common attack patterns
  rule {
    action   = "deny(403)"
    priority = "1000"
    match {
      expr {
        expression = "evaluatePreconfiguredExpr('sqli-stable')"
      }
    }
    description = "Block SQL injection attacks"
  }

  rule {
    action   = "deny(403)"
    priority = "1001"
    match {
      expr {
        expression = "evaluatePreconfiguredExpr('xss-stable')"
      }
    }
    description = "Block XSS attacks"
  }

  rule {
    action   = "deny(403)"
    priority = "1002"
    match {
      expr {
        expression = "evaluatePreconfiguredExpr('lfi-stable')"
      }
    }
    description = "Block Local File Inclusion attacks"
  }

  rule {
    action   = "deny(403)"
    priority = "1003"
    match {
      expr {
        expression = "evaluatePreconfiguredExpr('rfi-stable')"
      }
    }
    description = "Block Remote File Inclusion attacks"
  }

  rule {
    action   = "deny(403)"
    priority = "1004"
    match {
      expr {
        expression = "evaluatePreconfiguredExpr('scannerdetection-stable')"
      }
    }
    description = "Block scanner detection"
  }

  rule {
    action   = "deny(403)"
    priority = "1005"
    match {
      expr {
        expression = "evaluatePreconfiguredExpr('protocolattack-stable')"
      }
    }
    description = "Block protocol attacks"
  }

  rule {
    action   = "deny(403)"
    priority = "1006"
    match {
      expr {
        expression = "evaluatePreconfiguredExpr('sessionfixation-stable')"
      }
    }
    description = "Block session fixation attacks"
  }

  rule {
    action   = "deny(403)"
    priority = "1007"
    match {
      expr {
        expression = "evaluatePreconfiguredExpr('php-stable')"
      }
    }
    description = "Block common PHP attacks"
  }

  # Threat Intelligence
  rule {
    action   = "deny(403)"
    priority = "1100"
    match {
      expr {
        expression = "evaluatePreconfiguredExpr('threat-intelligence-stable', ['iplist-known-malicious-ips'])"
      }
    }
    description = "Block known malicious IPs using Threat Intelligence"
  }

  # Rate limiting rule
  rule {
    action   = "rate_based_ban"
    priority = "2000"
    match {
      versioned_expr = "SRC_IPS_V1"
      config {
        src_ip_ranges = ["*"]
      }
    }
    description = "Rate limiting rule"
    rate_limit_options {
      conform_action   = "allow"
      exceed_action    = "deny(429)"
      ban_duration_sec = var.rate_limit_ban_duration_sec

      rate_limit_threshold {
        count        = var.rate_limit_count
        interval_sec = var.rate_limit_interval_sec
      }
    }
  }

  # Geographic restriction (if needed for compliance)
  dynamic "rule" {
    for_each = var.environment == "prod" && length(var.allowed_country_codes) > 0 ? [1] : []
    content {
      action   = "allow"
      priority = "1500"
      match {
        expr {
          expression = "origin.region_code in ${jsonencode(var.allowed_country_codes)}"
        }
      }
      description = "Allow only specific countries"
    }
  }

  # Block specific regions known for attacks (if needed)
  dynamic "rule" {
    for_each = var.environment == "prod" ? [1] : []
    content {
      action   = "deny(403)"
      priority = "1600"
      match {
        expr {
          expression = "[\"CN\", \"RU\", \"KP\"].contains(origin.region_code)"
        }
      }
      description = "Block specific regions"
    }
  }

  # Adaptive protection
  adaptive_protection_config {
    layer_7_ddos_defense_config {
      enable          = true
      rule_visibility = "STANDARD"
    }
  }

  # Advanced DDoS protection (for production)
  dynamic "advanced_options_config" {
    for_each = var.environment == "prod" ? [1] : []
    content {
      log_level    = "VERBOSE"
      json_parsing = "STANDARD"

      json_custom_config {
        content_types = ["application/json", "application/json; charset=utf-8"]
      }
    }
  }
}

# Cloud Armor Edge Security Policy (for CDN)
resource "google_compute_security_policy" "edge_security_policy" {
  name        = "${local.policy_name}-edge"
  description = "Edge security policy for CDN"
  type        = "CLOUD_ARMOR_EDGE"

  # Default rule
  rule {
    action   = "allow"
    priority = "2147483647"
    match {
      versioned_expr = "SRC_IPS_V1"
      config {
        src_ip_ranges = ["*"]
      }
    }
    description = "Default allow rule for edge"
  }

  # Block malicious IPs at the edge
  rule {
    action   = "deny(403)"
    priority = "1000"
    match {
      versioned_expr = "SRC_IPS_V1"
      config {
        src_ip_ranges = [
          # Add known malicious IP ranges here
          "192.0.2.0/24", # Example - RFC5737 test range
        ]
      }
    }
    description = "Block known malicious IPs"
  }
}

# Service Account for Security Operations
resource "google_service_account" "security_sa" {
  account_id   = "${var.environment}-security-sa"
  display_name = "Security Operations Service Account"
  description  = "Service account for security operations in ${var.environment}"
}

# IAM roles for security service account
resource "google_project_iam_member" "security_roles" {
  for_each = toset([
    "roles/compute.securityAdmin",
    "roles/logging.viewer",
    "roles/monitoring.viewer",
    "roles/cloudsql.client"
  ])

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.security_sa.email}"
}

# Log sink for security events
resource "google_logging_project_sink" "security_sink" {
  name        = "${var.environment}-security-logs"
  destination = "storage.googleapis.com/${google_storage_bucket.security_logs.name}"

  # Filter for security-related logs
  filter = "protoPayload.@type=\"type.googleapis.com/google.cloud.audit.AuditLog\" OR resource.type=\"gce_firewall_rule\" OR resource.type=\"cloud_armor_security_policy\""

  # Use a unique writer
  unique_writer_identity = true
}

# Storage bucket for security logs
resource "google_storage_bucket" "security_logs" {
  name          = "${var.environment}-${var.project_id}-security-logs"
  location      = "US"
  storage_class = "COLDLINE"

  # Retention policy for compliance
  retention_policy {
    retention_period = 7776000 # 90 days
  }

  # Lifecycle management
  lifecycle_rule {
    condition {
      age = 365
    }
    action {
      type = "Delete"
    }
  }

  uniform_bucket_level_access = true

  labels = merge(var.labels, {
    purpose = "security-logs"
  })
}

# IAM binding for log sink to write to bucket
resource "google_storage_bucket_iam_member" "security_logs_writer" {
  bucket = google_storage_bucket.security_logs.name
  role   = "roles/storage.objectCreator"
  member = google_logging_project_sink.security_sink.writer_identity
}

# Monitoring alert for security policy violations
resource "google_monitoring_alert_policy" "security_violations" {
  display_name = "${var.environment} Security Policy Violations"
  combiner     = "OR"
  enabled      = true

  conditions {
    display_name = "High rate of blocked requests"

    condition_threshold {
      filter          = "metric.type=\"loadbalancing.googleapis.com/https/request_count\" AND resource.type=\"https_lb_rule\" AND metric.label.response_code_class=\"400\""
      duration        = "300s"
      comparison      = "COMPARISON_GT"
      threshold_value = 100

      aggregations {
        alignment_period   = "300s"
        per_series_aligner = "ALIGN_RATE"
      }
    }
  }

  notification_channels = var.notification_channels

  alert_strategy {
    auto_close = "1800s"
  }
}

# Binary Authorization policy (for container security)
resource "google_binary_authorization_policy" "policy" {
  admission_whitelist_patterns {
    name_pattern = "gcr.io/${var.project_id}/*"
  }

  default_admission_rule {
    evaluation_mode  = "REQUIRE_ATTESTATION"
    enforcement_mode = "ENFORCED_BLOCK_AND_AUDIT_LOG"

    require_attestations_by = [
      google_binary_authorization_attestor.attestor.name,
    ]
  }

  # Allow Google-managed base images
  admission_whitelist_patterns {
    name_pattern = "gcr.io/distroless/*"
  }

  admission_whitelist_patterns {
    name_pattern = "gcr.io/google-appengine/*"
  }

  cluster_admission_rules {
    cluster          = "projects/${var.project_id}/locations/*/clusters/*"
    evaluation_mode  = "REQUIRE_ATTESTATION"
    enforcement_mode = "ENFORCED_BLOCK_AND_AUDIT_LOG"
    require_attestations_by = [
      google_binary_authorization_attestor.attestor.name,
    ]
  }
}

# Binary Authorization attestor
resource "google_binary_authorization_attestor" "attestor" {
  name = "${var.environment}-attestor"

  attestation_authority_note {
    note_reference = google_container_analysis_note.note.name

    public_keys {
      ascii_armored_pgp_public_key = file("${path.module}/templates/public_key.asc")
    }
  }
}

# Container Analysis note
resource "google_container_analysis_note" "note" {
  name = "${var.environment}-attestor-note"

  attestation_authority {
    hint {
      human_readable_name = "Attestor Note for ${var.environment}"
    }
  }
}
