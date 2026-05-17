# ============================================================
# CONSUMER MODULE - VARIABLES
# These are the inputs this module accepts
# Values are passed in from the root main.tf when calling
# ============================================================

# Project name - used as prefix for all resource names
# Passed in from root main.tf -> var.project_name
variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
}

# Subnet where the Consumer EC2 will be launched
# Passed in from root main.tf -> module.networking.public_subnet_2_id
variable "subnet_id" {
  description = "Subnet ID where the consumer EC2 will be launched"
  type        = string
}

# Security group that controls access to this EC2
# Passed in from root main.tf -> module.networking.consumer_security_group_id
variable "security_group_id" {
  description = "Security group ID for the consumer EC2"
  type        = string
}

# t3.medium is enough for the Python consumer service and Trino
# Passed in from root main.tf -> var.consumer_instance_type (or uses default)
variable "instance_type" {
  description = "EC2 instance type for the consumer server"
  type        = string
  default     = "t3.small"
}

# Private IP of the Kafka EC2
# Needed by the Python consumer to connect to Kafka and read messages
# Passed in from root main.tf -> module.kafka.kafka_private_ip
variable "kafka_private_ip" {
  description = "Private IP address of the Kafka EC2"
  type        = string
}

# IAM instance profile to attach to the Consumer EC2
# Gives the EC2 permission to write to S3 Tables without hardcoded credentials
# Passed in from root main.tf -> module.iam.consumer_instance_profile_name
variable "instance_profile_name" {
  description = "IAM instance profile name for the consumer EC2"
  type        = string
}

# IAM role name for attaching the S3 Tables permissions policy
# Passed in from root main.tf -> module.iam.consumer_role_name
variable "consumer_role_name" {
  description = "IAM role name for the consumer EC2"
  type        = string
}

# AWS region - needed by PyIceberg to connect to S3 Tables
# Passed in from root main.tf -> var.aws_region
variable "aws_region" {
  description = "AWS region"
  type        = string
}

# SSH key pair name for EC2 access
# Passed in from root main.tf -> var.key_name
variable "key_name" {
  description = "Name of the SSH key pair for EC2 access"
  type        = string
}

