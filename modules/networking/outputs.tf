# ============================================================
# NETWORKING MODULE - OUTPIUTS
# ============================================================
#
# These outputs expose the networking resource IDs to other modules that need them

output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "public_subnet_1_id" {
  description = "ID of public subnet 1 - hosts Kafka EC2"
  value       = aws_subnet.public_1.id
}

output "public_subnet_2_id" {
  description = "ID of public subnet 2 - hosts PostgreSQL and Consumer EC2"
  value       = aws_subnet.public_2.id
}

output "kafka_security_group_id" {
  description = "Security group ID for Kafka EC2"
  value       = aws_security_group.kafka.id
}

output "database_security_group_id" {
  description = "Security group ID for PostgreSQL EC2"
  value       = aws_security_group.database.id
}

output "consumer_security_group_id" {
  description = "Security group ID for consumer EC2"
  value       = aws_security_group.consumer.id
}