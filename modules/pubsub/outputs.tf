output "main_topic_name" {
  description = "Name of the main Pub/Sub topic"
  value       = google_pubsub_topic.main_topic.name
}

output "main_topic_id" {
  description = "ID of the main Pub/Sub topic"
  value       = google_pubsub_topic.main_topic.id
}

output "main_subscription_name" {
  description = "Name of the main subscription"
  value       = google_pubsub_subscription.main_subscription.name
}

output "batch_subscription_name" {
  description = "Name of the batch subscription"
  value       = google_pubsub_subscription.batch_subscription.name
}

output "notification_topic_name" {
  description = "Name of the notification topic"
  value       = google_pubsub_topic.notification_topic.name
}

output "email_notifications_subscription" {
  description = "Name of the email notifications subscription"
  value       = google_pubsub_subscription.email_notifications.name
}

output "sms_notifications_subscription" {
  description = "Name of the SMS notifications subscription"
  value       = google_pubsub_subscription.sms_notifications.name
}

output "monitoring_topic_name" {
  description = "Name of the monitoring topic"
  value       = google_pubsub_topic.monitoring_topic.name
}

output "dead_letter_topic_name" {
  description = "Name of the dead letter topic"
  value       = google_pubsub_topic.dead_letter_topic.name
}

output "event_schema_id" {
  description = "ID of the event schema"
  value       = google_pubsub_schema.event_schema.id
}
