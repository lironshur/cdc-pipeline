# ============================================================
# KAFKA MODULE - OUTPUTS
# ============================================================

# Private IP of the Kafka EC2
# Needed by the consumer module to connect to Kafka
# and read messages from the cdc.orders topic
output "kafka_private_ip" {
  description = "Private IP address of the Kafka EC2"
  value       = aws_instance.kafka.private_ip
}

# Public IP of the Kafka EC2
# Used for SSH access during debugging
# Also used to access Control Center UI at http://<public-ip>:9021
output "kafka_public_ip" {
  description = "Public IP address of the Kafka EC2"
  value       = aws_instance.kafka.public_ip
}