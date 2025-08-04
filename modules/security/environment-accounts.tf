# Environment-specific service accounts for production isolation

locals {
  environment_accounts = {
    "dev" = {
      name         = "dev-service-account"
      display_name = "Development Environment Service Account"
      description  = "Service account for development environment workloads"
    }
    "stage" = {
      name         = "stage-service-account"
      display_name = "Staging Environment Service Account"
      description  = "Service account for staging environment workloads"
    }
    "prod" = {
      name         = "prod-service-account"
      display_name = "Production Environment Service Account"
      description  = "Service account for production environment workloads"
    }
  }
}

# Environment-specific service accounts
resource "google_service_account" "environment_sa" {
  for_each = local.environment_accounts

  account_id   = each.value.name
  display_name = each.value.display_name
  description  = each.value.description
}

# Enhanced Workload Identity Pool for environment-specific access
resource "google_iam_workload_identity_pool_provider" "github_env_specific" {
  for_each = var.workload_identity_pool_id != "" ? local.environment_accounts : {}

  workload_identity_pool_id          = var.workload_identity_pool_id
  workload_identity_pool_provider_id = "github-${each.key}"
  display_name                       = "GitHub Actions Provider - ${title(each.key)}"
  description                        = "OIDC identity pool provider for GitHub Actions - ${each.key} environment"

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }

  attribute_mapping = {
    "google.subject"             = "assertion.sub"
    "attribute.actor"            = "assertion.actor"
    "attribute.repository"       = "assertion.repository"
    "attribute.repository_owner" = "assertion.repository_owner"
    "attribute.ref"              = "assertion.ref"
    "attribute.environment"      = "assertion.environment"
  }

  # Environment-specific attribute conditions
  attribute_condition = <<-EOF
    assertion.repository == "pekka/cloudrun" &&
    assertion.environment == "${each.key}" &&
    (assertion.ref.startsWith("refs/heads/main") || 
     (assertion.ref.startsWith("refs/heads/develop") && "${each.key}" != "prod") ||
     assertion.ref.startsWith("refs/pull/")) &&
    assertion.actor != "dependabot[bot]" &&
    assertion.actor != ""
  EOF
}

# IAM binding for environment-specific Workload Identity
resource "google_service_account_iam_binding" "env_workload_identity" {
  for_each = var.workload_identity_pool_name != "" ? local.environment_accounts : {}

  service_account_id = google_service_account.environment_sa[each.key].name
  role               = "roles/iam.workloadIdentityUser"

  members = [
    "principalSet://iam.googleapis.com/${var.workload_identity_pool_name}/attribute.repository/pekka/cloudrun/attribute.environment/${each.key}"
  ]
}

# Environment-specific IAM roles with least privilege
resource "google_project_iam_member" "env_specific_roles" {
  for_each = {
    # Development environment - more permissive for testing
    "dev-run-developer"           = { env = "dev", role = "roles/run.developer" }
    "dev-storage-admin"           = { env = "dev", role = "roles/storage.objectAdmin" }
    "dev-cloudsql-client"         = { env = "dev", role = "roles/cloudsql.client" }
    "dev-secretmanager-accessor"  = { env = "dev", role = "roles/secretmanager.secretAccessor" }
    "dev-artifactregistry-writer" = { env = "dev", role = "roles/artifactregistry.writer" }
    "dev-logging-writer"          = { env = "dev", role = "roles/logging.logWriter" }
    "dev-monitoring-writer"       = { env = "dev", role = "roles/monitoring.metricWriter" }

    # Staging environment - production-like but with deploy permissions
    "stage-run-developer"           = { env = "stage", role = "roles/run.developer" }
    "stage-storage-admin"           = { env = "stage", role = "roles/storage.objectAdmin" }
    "stage-cloudsql-client"         = { env = "stage", role = "roles/cloudsql.client" }
    "stage-secretmanager-accessor"  = { env = "stage", role = "roles/secretmanager.secretAccessor" }
    "stage-artifactregistry-writer" = { env = "stage", role = "roles/artifactregistry.writer" }
    "stage-logging-writer"          = { env = "stage", role = "roles/logging.logWriter" }
    "stage-monitoring-writer"       = { env = "stage", role = "roles/monitoring.metricWriter" }

    # Production environment - most restrictive, deploy-only
    "prod-run-deployer"            = { env = "prod", role = "roles/run.deployer" }
    "prod-storage-objectViewer"    = { env = "prod", role = "roles/storage.objectViewer" }
    "prod-cloudsql-client"         = { env = "prod", role = "roles/cloudsql.client" }
    "prod-secretmanager-accessor"  = { env = "prod", role = "roles/secretmanager.secretAccessor" }
    "prod-artifactregistry-reader" = { env = "prod", role = "roles/artifactregistry.reader" }
    "prod-logging-writer"          = { env = "prod", role = "roles/logging.logWriter" }
    "prod-monitoring-writer"       = { env = "prod", role = "roles/monitoring.metricWriter" }
  }

  project = var.project_id
  role    = each.value.role
  member  = "serviceAccount:${google_service_account.environment_sa[each.value.env].email}"

  depends_on = [google_service_account.environment_sa]
}

# Cross-environment access restrictions
resource "google_organization_policy" "restrict_cross_env_access" {
  count = var.organization_id != "" && var.workload_identity_pool_name != "" ? 1 : 0

  org_id     = var.organization_id
  constraint = "constraints/iam.allowedPolicyMemberDomains"

  list_policy {
    allow {
      values = [
        "serviceAccount:${google_service_account.environment_sa["dev"].email}",
        "serviceAccount:${google_service_account.environment_sa["stage"].email}",
        "serviceAccount:${google_service_account.environment_sa["prod"].email}"
      ]
    }
  }

  depends_on = [google_service_account.environment_sa]
}
