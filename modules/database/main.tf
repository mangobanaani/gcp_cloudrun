# Local values for consistent naming
locals {
  instance_name = "${var.environment}-postgres-instance"
  database_name = var.database_name
  user_name     = var.database_user
}

# Random password for database user
resource "random_password" "db_password" {
  length  = 32
  special = true
}

# Secret Manager secret for database password
resource "google_secret_manager_secret" "db_password" {
  secret_id = "${local.instance_name}-password"

  labels = var.labels

  replication {
    auto {}
  }
}

resource "google_secret_manager_secret_version" "db_password" {
  secret      = google_secret_manager_secret.db_password.id
  secret_data = random_password.db_password.result
}

# Private IP allocation for VPC peering
resource "google_compute_global_address" "private_ip_allocation" {
  name          = "${local.instance_name}-private-ip"
  purpose       = "VPC_PEERING"
  address_type  = "INTERNAL"
  prefix_length = 16
  network       = var.vpc_id
}

# VPC peering connection
resource "google_service_networking_connection" "private_vpc_connection" {
  network                 = var.vpc_id
  service                 = "servicenetworking.googleapis.com"
  reserved_peering_ranges = [google_compute_global_address.private_ip_allocation.name]
}

# Cloud SQL instance
resource "google_sql_database_instance" "postgres" {
  name             = local.instance_name
  database_version = var.database_version
  region           = var.region

  settings {
    tier              = var.instance_tier
    availability_type = var.ha_enabled ? "REGIONAL" : "ZONAL"
    disk_type         = var.disk_type
    disk_size         = var.disk_size
    disk_autoresize   = true

    # Backup configuration
    backup_configuration {
      enabled                        = var.backup_enabled
      start_time                     = "03:00"
      location                       = var.region
      point_in_time_recovery_enabled = true
      transaction_log_retention_days = 7
      backup_retention_settings {
        retained_backups = 30
        retention_unit   = "COUNT"
      }
    }

    # IP configuration
    ip_configuration {
      ipv4_enabled                                  = false
      private_network                               = var.vpc_id
      enable_private_path_for_google_cloud_services = true

      # Authorized networks (for development)
      dynamic "authorized_networks" {
        for_each = var.authorized_networks
        content {
          name  = "authorized-network-${authorized_networks.key}"
          value = authorized_networks.value
        }
      }
    }

    # Maintenance window
    maintenance_window {
      day          = 7 # Sunday
      hour         = 4 # 4 AM
      update_track = "stable"
    }

    # Database flags for performance
    database_flags {
      name  = "shared_preload_libraries"
      value = "pg_stat_statements"
    }

    database_flags {
      name  = "log_statement"
      value = "all"
    }

    database_flags {
      name  = "log_min_duration_statement"
      value = "1000" # Log queries taking more than 1 second
    }

    # Insights configuration
    insights_config {
      query_insights_enabled  = true
      query_string_length     = 1024
      record_application_tags = true
      record_client_address   = true
    }

    user_labels = var.labels
  }

  deletion_protection = var.environment == "prod" ? true : false

  depends_on = [google_service_networking_connection.private_vpc_connection]
}

# Database
resource "google_sql_database" "database" {
  name      = local.database_name
  instance  = google_sql_database_instance.postgres.name
  charset   = "UTF8"
  collation = "en_US.UTF8"
}

# Database user
resource "google_sql_user" "user" {
  name     = local.user_name
  instance = google_sql_database_instance.postgres.name
  password = random_password.db_password.result
}

# Additional read replica for production
resource "google_sql_database_instance" "read_replica" {
  count                = var.environment == "prod" ? 1 : 0
  name                 = "${local.instance_name}-read-replica"
  database_version     = var.database_version
  region               = var.region
  master_instance_name = google_sql_database_instance.postgres.name

  settings {
    tier              = var.instance_tier
    availability_type = "ZONAL"
    disk_type         = var.disk_type
    disk_size         = var.disk_size
    disk_autoresize   = true

    ip_configuration {
      ipv4_enabled    = false
      private_network = var.vpc_id
    }

    user_labels = merge(var.labels, {
      role = "read-replica"
    })
  }

  replica_configuration {
    failover_target = false
  }
}

# Monitoring - Database CPU utilization alert
resource "google_monitoring_alert_policy" "database_cpu" {
  display_name = "${local.instance_name} High CPU Usage"
  combiner     = "OR"
  enabled      = true

  conditions {
    display_name = "Database CPU > 80%"

    condition_threshold {
      filter          = "metric.type=\"cloudsql.googleapis.com/database/cpu/utilization\" AND resource.type=\"cloudsql_database\" AND resource.label.database_id=\"${var.project_id}:${google_sql_database_instance.postgres.name}\""
      duration        = "300s"
      comparison      = "COMPARISON_GT"
      threshold_value = 0.8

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

# Monitoring - Database memory utilization alert
resource "google_monitoring_alert_policy" "database_memory" {
  display_name = "${local.instance_name} High Memory Usage"
  combiner     = "OR"
  enabled      = true

  conditions {
    display_name = "Database Memory > 90%"

    condition_threshold {
      filter          = "metric.type=\"cloudsql.googleapis.com/database/memory/utilization\" AND resource.type=\"cloudsql_database\" AND resource.label.database_id=\"${var.project_id}:${google_sql_database_instance.postgres.name}\""
      duration        = "300s"
      comparison      = "COMPARISON_GT"
      threshold_value = 0.9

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
