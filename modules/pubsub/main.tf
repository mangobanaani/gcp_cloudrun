# Local values for consistent naming
locals {
  topic_prefix = "${var.environment}-cloudrun"
}

# Main topic for application events
resource "google_pubsub_topic" "main_topic" {
  name = "${local.topic_prefix}-events"

  labels = var.labels

  # Message retention
  message_retention_duration = "86400s" # 24 hours

  # Message storage policy
  message_storage_policy {
    allowed_persistence_regions = [] # Use default
  }

  # Schema settings
  schema_settings {
    schema   = google_pubsub_schema.event_schema.id
    encoding = "JSON"
  }
}

# Dead letter topic
resource "google_pubsub_topic" "dead_letter_topic" {
  name = "${local.topic_prefix}-dead-letter"

  labels = merge(var.labels, {
    purpose = "dead-letter"
  })

  message_retention_duration = "604800s" # 7 days
}

# Main subscription for processing events
resource "google_pubsub_subscription" "main_subscription" {
  name  = "${local.topic_prefix}-events-subscription"
  topic = google_pubsub_topic.main_topic.name

  labels = var.labels

  # Acknowledgment deadline
  ack_deadline_seconds = 600 # 10 minutes

  # Message retention
  message_retention_duration = "86400s" # 24 hours

  # Retry policy
  retry_policy {
    minimum_backoff = "10s"
    maximum_backoff = "600s"
  }

  # Dead letter policy
  dead_letter_policy {
    dead_letter_topic     = google_pubsub_topic.dead_letter_topic.id
    max_delivery_attempts = 5
  }

  # Expiration policy
  expiration_policy {
    ttl = "86400s" # 24 hours
  }

  # Push configuration for Cloud Functions
  push_config {
    push_endpoint = "" # Will be set by Cloud Function module

    attributes = {
      x-goog-version = "v1"
    }

    oidc_token {
      service_account_email = "" # Will be set by Cloud Function module
    }
  }
}

# Subscription for batch processing
resource "google_pubsub_subscription" "batch_subscription" {
  name  = "${local.topic_prefix}-batch-subscription"
  topic = google_pubsub_topic.main_topic.name

  labels = merge(var.labels, {
    purpose = "batch-processing"
  })

  ack_deadline_seconds       = 600
  message_retention_duration = "86400s"

  # Pull delivery for batch jobs
  # No push_config means pull delivery
}

# Topic for user notifications
resource "google_pubsub_topic" "notification_topic" {
  name = "${local.topic_prefix}-notifications"

  labels = merge(var.labels, {
    purpose = "notifications"
  })

  message_retention_duration = "3600s" # 1 hour
}

# Subscription for email notifications
resource "google_pubsub_subscription" "email_notifications" {
  name  = "${local.topic_prefix}-email-notifications"
  topic = google_pubsub_topic.notification_topic.name

  labels = merge(var.labels, {
    purpose = "email-notifications"
  })

  ack_deadline_seconds = 60

  # Filter for email notifications
  filter = "attributes.type=\"email\""
}

# Subscription for SMS notifications
resource "google_pubsub_subscription" "sms_notifications" {
  name  = "${local.topic_prefix}-sms-notifications"
  topic = google_pubsub_topic.notification_topic.name

  labels = merge(var.labels, {
    purpose = "sms-notifications"
  })

  ack_deadline_seconds = 60

  # Filter for SMS notifications
  filter = "attributes.type=\"sms\""
}

# Schema for event validation
resource "google_pubsub_schema" "event_schema" {
  name = "${local.topic_prefix}-event-schema"
  type = "AVRO"
  definition = jsonencode({
    type = "record"
    name = "Event"
    fields = [
      {
        name = "id"
        type = "string"
      },
      {
        name = "timestamp"
        type = "long"
      },
      {
        name = "event_type"
        type = "string"
      },
      {
        name = "source"
        type = "string"
      },
      {
        name    = "data"
        type    = ["null", "string"]
        default = null
      }
    ]
  })
}

# Monitoring topic for system metrics
resource "google_pubsub_topic" "monitoring_topic" {
  name = "${local.topic_prefix}-monitoring"

  labels = merge(var.labels, {
    purpose = "monitoring"
  })

  message_retention_duration = "3600s"
}

# Subscription for monitoring alerts
resource "google_pubsub_subscription" "monitoring_subscription" {
  name  = "${local.topic_prefix}-monitoring-subscription"
  topic = google_pubsub_topic.monitoring_topic.name

  labels = merge(var.labels, {
    purpose = "monitoring"
  })

  ack_deadline_seconds = 300
}
