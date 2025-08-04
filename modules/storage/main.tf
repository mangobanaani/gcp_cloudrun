# Local values for consistent naming
locals {
  bucket_prefix = "${var.environment}-${var.project_id}"
}

# Main application storage bucket
resource "google_storage_bucket" "app_bucket" {
  name          = "${local.bucket_prefix}-app-storage"
  location      = var.storage_location
  storage_class = var.storage_class

  labels = var.labels

  # Versioning
  versioning {
    enabled = true
  }

  # Lifecycle management
  lifecycle_rule {
    condition {
      age = 30
    }
    action {
      type          = "SetStorageClass"
      storage_class = "NEARLINE"
    }
  }

  lifecycle_rule {
    condition {
      age = 90
    }
    action {
      type          = "SetStorageClass"
      storage_class = "COLDLINE"
    }
  }

  lifecycle_rule {
    condition {
      age = 365
    }
    action {
      type = "Delete"
    }
  }

  # CORS configuration
  cors {
    origin          = var.cors_origins
    method          = ["GET", "HEAD", "PUT", "POST", "DELETE"]
    response_header = ["*"]
    max_age_seconds = 3600
  }

  # Uniform bucket-level access
  uniform_bucket_level_access = true

  # Encryption
  encryption {
    default_kms_key_name = google_kms_crypto_key.storage_key.id
  }

  depends_on = [google_kms_crypto_key_iam_binding.storage_key_binding]
}

# Static assets bucket
resource "google_storage_bucket" "static_assets" {
  name          = "${local.bucket_prefix}-static-assets"
  location      = var.storage_location
  storage_class = var.storage_class

  labels = merge(var.labels, {
    purpose = "static-assets"
  })

  # Public read access for static assets
  uniform_bucket_level_access = true

  # Website configuration
  website {
    main_page_suffix = "index.html"
    not_found_page   = "404.html"
  }

  # CORS configuration for static assets
  cors {
    origin          = var.cors_origins
    method          = ["GET", "HEAD"]
    response_header = ["Content-Type", "Cache-Control"]
    max_age_seconds = 86400
  }
}

# Public access for static assets bucket
resource "google_storage_bucket_iam_binding" "static_assets_public" {
  bucket = google_storage_bucket.static_assets.name
  role   = "roles/storage.objectViewer"
  members = [
    "allUsers",
  ]
}

# Backup bucket
resource "google_storage_bucket" "backup_bucket" {
  name          = "${local.bucket_prefix}-backups"
  location      = var.storage_location
  storage_class = "COLDLINE"

  labels = merge(var.labels, {
    purpose = "backups"
  })

  # Versioning for backups
  versioning {
    enabled = true
  }

  # Lifecycle management for backups
  lifecycle_rule {
    condition {
      age                = 30
      num_newer_versions = 5
    }
    action {
      type = "Delete"
    }
  }

  # Retention policy for compliance
  retention_policy {
    retention_period = 2592000 # 30 days
  }

  uniform_bucket_level_access = true
}

# Functions source code bucket
resource "google_storage_bucket" "functions_bucket" {
  name          = "${local.bucket_prefix}-functions"
  location      = var.storage_location
  storage_class = var.storage_class

  labels = merge(var.labels, {
    purpose = "cloud-functions"
  })

  uniform_bucket_level_access = true

  # Lifecycle management for function artifacts
  lifecycle_rule {
    condition {
      age = 90
    }
    action {
      type = "Delete"
    }
  }
}

# Terraform state bucket (if using GCS backend)
resource "google_storage_bucket" "terraform_state" {
  name          = "${local.bucket_prefix}-terraform-state"
  location      = var.storage_location
  storage_class = var.storage_class

  labels = merge(var.labels, {
    purpose = "terraform-state"
  })

  # Versioning is critical for state files
  versioning {
    enabled = true
  }

  # Prevent accidental deletion
  lifecycle_rule {
    condition {
      age                = 90
      num_newer_versions = 10
    }
    action {
      type = "Delete"
    }
  }

  uniform_bucket_level_access = true
}

# KMS Key Ring for encryption
resource "google_kms_key_ring" "storage_keyring" {
  name     = "${var.environment}-storage-keyring"
  location = var.region
}

# KMS Key for storage encryption
resource "google_kms_crypto_key" "storage_key" {
  name            = "${var.environment}-storage-key"
  key_ring        = google_kms_key_ring.storage_keyring.id
  rotation_period = "7776000s" # 90 days

  lifecycle {
    prevent_destroy = true
  }

  labels = var.labels
}

# IAM binding for storage service account to use KMS key
resource "google_kms_crypto_key_iam_binding" "storage_key_binding" {
  crypto_key_id = google_kms_crypto_key.storage_key.id
  role          = "roles/cloudkms.cryptoKeyEncrypterDecrypter"

  members = [
    "serviceAccount:service-${data.google_project.current.number}@gs-project-accounts.iam.gserviceaccount.com",
  ]
}

# Data source to get project number
data "google_project" "current" {
  project_id = var.project_id
}

# Cloud Storage notifications to Pub/Sub (for file processing)
resource "google_pubsub_topic" "storage_notifications" {
  name = "${var.environment}-storage-notifications"

  labels = var.labels
}

resource "google_storage_notification" "app_bucket_notification" {
  bucket         = google_storage_bucket.app_bucket.name
  payload_format = "JSON_API_V1"
  topic          = google_pubsub_topic.storage_notifications.id
  event_types    = ["OBJECT_FINALIZE", "OBJECT_DELETE"]

  depends_on = [google_pubsub_topic_iam_binding.storage_notification_binding]
}

# IAM binding for storage notifications
resource "google_pubsub_topic_iam_binding" "storage_notification_binding" {
  topic = google_pubsub_topic.storage_notifications.name
  role  = "roles/pubsub.publisher"

  members = [
    "serviceAccount:service-${data.google_project.current.number}@gs-project-accounts.iam.gserviceaccount.com",
  ]
}
