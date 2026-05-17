# ============================================================
# DATABASE MODULE - OUTPUTS
# ============================================================

# Private IP of the PostgreSQL EC2
# Needed by the Kafka module to configure the Debezium connector
output "database_private_ip" {
  description = "Private IP address of the PostgreSQL EC2"
  value       = aws_instance.database.private_ip
}

# Public IP of the PostgreSQL EC2
# Used for SSH access during debugging
output "database_public_ip" {
  description = "Public IP address of the PostgreSQL EC2"
  value       = aws_instance.database.public_ip
}