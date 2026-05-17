# ============================================================
# MAIN - OUTPUTS
# ============================================================
# These outputs are printed after terraform apply completes
# They give you all the information needed to access and verify the pipeline

# SSH access to each EC2
output "database_public_ip" {
  description = "SSH into PostgreSQL EC2: ssh ubuntu@<ip>"
  value       = module.database.database_public_ip
}

output "kafka_public_ip" {
  description = "SSH into Kafka EC2: ssh ubuntu@<ip>"
  value       = module.kafka.kafka_public_ip
}

output "consumer_public_ip" {
  description = "SSH into Consumer EC2: ssh ubuntu@<ip>"
  value       = module.consumer.consumer_public_ip
}

# Web UIs
output "control_center_url" {
  description = "Confluent Control Center UI - shows pipeline activity"
  value       = "http://${module.kafka.kafka_public_ip}:9021"
}

output "trino_url" {
  description = "Trino UI - use this to query S3 Tables and verify data"
  value       = "http://${module.consumer.consumer_public_ip}:8080"
}

# S3 Tables info
output "s3tables_bucket_name" {
  description = "S3 Tables bucket name"
  value       = module.consumer.s3tables_bucket_name
}

output "s3tables_bucket_arn" {
  description = "S3 Tables bucket ARN"
  value       = module.consumer.s3tables_bucket_arn
}