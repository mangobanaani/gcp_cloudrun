output "instance_name" {
  description = "Name of the Cloud SQL instance"
  value       = google_sql_database_instance.postgres.name
}

output "connection_name" {
  description = "Connection name for the Cloud SQL instance"
  value       = google_sql_database_instance.postgres.connection_name
}

output "private_ip_address" {
  description = "Private IP address of the Cloud SQL instance"
  value       = google_sql_database_instance.postgres.private_ip_address
}

output "database_name" {
  description = "Name of the database"
  value       = google_sql_database.database.name
}

output "database_user" {
  description = "Database user name"
  value       = google_sql_user.user.name
}

output "database_url" {
  description = "Database connection URL (without password)"
  value       = "postgresql://${google_sql_user.user.name}@${google_sql_database_instance.postgres.private_ip_address}:5432/${google_sql_database.database.name}"
  sensitive   = false
}

output "password_secret_name" {
  description = "Name of the Secret Manager secret containing the database password"
  value       = google_secret_manager_secret.db_password.secret_id
}

output "read_replica_connection_name" {
  description = "Connection name for the read replica (if exists)"
  value       = var.environment == "prod" ? google_sql_database_instance.read_replica[0].connection_name : null
}

output "read_replica_private_ip" {
  description = "Private IP address of the read replica (if exists)"
  value       = var.environment == "prod" ? google_sql_database_instance.read_replica[0].private_ip_address : null
}
