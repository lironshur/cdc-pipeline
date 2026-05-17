# ============================================================
# KAFKA MODULE - VARIABLES
# These are the inputs this module accepts
# Values are passed in from the root main.tf when calling
# ============================================================

# Project name - used as prefix for all resource names
# Passed in from root main.tf -> var.project_name
variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
}

# Subnet where the Kafka EC2 will be launched
# Passed in from root main.tf -> module.networking.public_subnet_1_id
variable "subnet_id" {
  description = "Subnet ID where the Kafka EC2 will be launched"
  type        = string
}

# Security group that controls access to this EC2
# Passed in from root main.tf -> module.networking.kafka_security_group_id
variable "security_group_id" {
  description = "Security group ID for the Kafka EC2"
  type        = string
}

# t3.xlarge is the minimum for running all Confluent Platform components
# Kafka broker + Schema Registry + Kafka Connect + Control Center
variable "instance_type" {
  description = "EC2 instance type for the Kafka server"
  type        = string
  default     = "t3.small"
}

# Private IP of the PostgreSQL EC2
# Needed by Debezium connector to connect to PostgreSQL for CDC
# Passed in from root main.tf -> module.database.database_private_ip
variable "database_private_ip" {
  description = "Private IP address of the PostgreSQL EC2"
  type        = string
}

# Password for the Debezium PostgreSQL user
# Needed by Debezium connector config to authenticate with PostgreSQL
# Passed in from root main.tf -> var.debezium_db_password
variable "debezium_db_password" {
  description = "Password for the Debezium database user"
  type        = string
  sensitive   = true
}

# SSH key pair name for EC2 access
# Passed in from root main.tf -> var.key_name
variable "key_name" {
  description = "Name of the SSH key pair for EC2 access"
  type        = string
}
