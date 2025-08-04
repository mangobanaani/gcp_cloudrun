# Enable required APIs
resource "google_project_service" "apis" {
  for_each = toset([
    "run.googleapis.com",
    "cloudbuild.googleapis.com",
    "artifactregistry.googleapis.com",
    "sqladmin.googleapis.com",
    "storage.googleapis.com",
    "pubsub.googleapis.com",
    "cloudfunctions.googleapis.com",
    "cloudscheduler.googleapis.com",
    "monitoring.googleapis.com",
    "logging.googleapis.com",
    "dns.googleapis.com",
    "compute.googleapis.com",
    "container.googleapis.com",
    "secretmanager.googleapis.com",
    "iamcredentials.googleapis.com",
    "sts.googleapis.com",
    "cloudresourcemanager.googleapis.com"
  ])

  service = each.value
  project = var.project_id

  disable_on_destroy = false
}

# Artifact Registry for container images
resource "google_artifact_registry_repository" "container_repo" {
  repository_id = "cloudrun-containers"
  location      = var.region
  format        = "DOCKER"

  description = "Container registry for Cloud Run applications"

  labels = var.labels

  depends_on = [google_project_service.apis]
}

# Artifact Registry for Cloud Functions
resource "google_artifact_registry_repository" "function_repo" {
  repository_id = "cloudrun-functions"
  location      = var.region
  format        = "DOCKER"

  description = "Container registry for Cloud Functions"

  labels = var.labels

  depends_on = [google_project_service.apis]
}

# Cloud DNS managed zone (for shared domain)
resource "google_dns_managed_zone" "main" {
  name        = "cloudrun-zone"
  dns_name    = "cloudrun.example.com."
  description = "Main DNS zone for Cloud Run services"

  labels = var.labels

  dnssec_config {
    state = "on"
  }

  depends_on = [google_project_service.apis]
}

# Workload Identity Pool for CI/CD
resource "google_iam_workload_identity_pool" "cicd" {
  workload_identity_pool_id = "cicd-pool"
  display_name              = "CI/CD Workload Identity Pool"
  description               = "Workload Identity Pool for CI/CD pipelines"

  depends_on = [google_project_service.apis]
}

# Workload Identity Provider for GitHub Actions
resource "google_iam_workload_identity_pool_provider" "github" {
  workload_identity_pool_id          = google_iam_workload_identity_pool.cicd.workload_identity_pool_id
  workload_identity_pool_provider_id = "github-provider"
  display_name                       = "GitHub Actions Provider"

  oidc {
    issuer_uri        = "https://token.actions.githubusercontent.com"
    allowed_audiences = []
  }

  attribute_mapping = {
    "google.subject"        = "assertion.sub"
    "attribute.actor"       = "assertion.actor"
    "attribute.repository"  = "assertion.repository"
    "attribute.ref"         = "assertion.ref"
    "attribute.environment" = "assertion.environment"
  }

  # Enhanced security with attribute conditions
  attribute_condition = <<-EOF
    assertion.repository == "pekka/cloudrun" &&
    (assertion.ref.startsWith("refs/heads/main") || 
     assertion.ref.startsWith("refs/heads/develop") ||
     assertion.ref.startsWith("refs/pull/")) &&
    assertion.actor != "dependabot[bot]" &&
    assertion.actor != ""
  EOF
}

# Service account for CI/CD
resource "google_service_account" "cicd" {
  account_id   = "cicd-service-account"
  display_name = "CI/CD Service Account"
  description  = "Service account for CI/CD pipelines"
}

# IAM binding for Workload Identity
resource "google_service_account_iam_binding" "cicd_workload_identity" {
  service_account_id = google_service_account.cicd.name
  role               = "roles/iam.workloadIdentityUser"

  members = [
    "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.cicd.name}/attribute.repository/pekka/cloudrun"
  ]
}

# IAM roles for CI/CD service account - LEAST PRIVILEGE
resource "google_project_iam_member" "cicd_roles" {
  for_each = toset([
    # Cloud Run permissions - developer role instead of admin
    "roles/run.developer",

    # Cloud SQL permissions - client access only
    "roles/cloudsql.client",
    "roles/cloudsql.instanceUser",

    # Storage permissions - object admin for specific operations
    "roles/storage.objectAdmin",

    # Artifact Registry permissions - writer access for image pushes
    "roles/artifactregistry.writer",

    # Cloud Functions permissions - developer role
    "roles/cloudfunctions.developer",

    # Cloud Scheduler permissions - job runner only
    "roles/cloudscheduler.jobRunner",

    # Pub/Sub permissions - editor for topic/subscription management
    "roles/pubsub.editor",

    # Monitoring permissions - metric writer only
    "roles/monitoring.metricWriter",

    # Logging permissions - log writer only
    "roles/logging.logWriter",

    # DNS permissions - reader access for zone info
    "roles/dns.reader",

    # Compute permissions - network user for VPC access
    "roles/compute.networkUser",
    "roles/compute.viewer",

    # Secret Manager permissions - secret accessor only
    "roles/secretmanager.secretAccessor",

    # Service Account permissions - required for impersonation
    "roles/iam.serviceAccountUser",
    "roles/iam.serviceAccountTokenCreator"
  ])

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.cicd.email}"
}

# Enhanced security module configuration
module "security" {
  source = "../../modules/security"

  project_id                  = var.project_id
  region                      = var.region
  environment                 = "common"
  organization_id             = var.organization_id
  organization_domain         = var.organization_domain
  cicd_service_account_email  = google_service_account.cicd.email
  emergency_access_group      = var.emergency_access_group
  notification_channels       = var.notification_channels
  workload_identity_pool_name = google_iam_workload_identity_pool.cicd.name
  workload_identity_pool_id   = google_iam_workload_identity_pool.cicd.workload_identity_pool_id

  labels = {
    environment = "common"
    project     = var.project_id
    managed_by  = "terraform"
    security    = "enhanced"
  }
}
