# ============================================================
# NETWORKING MODULE - VARIABLES
# These are the inputs this module accepts
# Values are passed in from the root main.tf when calling
# ============================================================

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
}

# AWS region - needed to assign subnets to availability zones
variable "aws_region" {
  description = "AWS region"
  type        = string
}

# VPC CIDR - defines the IP range for the entire VPC
variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

# Subnet 1 CIDR - hosts EC2 #1 (Kafka + Confluent Platform)
variable "public_subnet_1_cidr" {
  description = "CIDR block for public subnet 1"
  type        = string
  default     = "10.0.1.0/24"
}

# Subnet 2 CIDR - hosts EC2 #2 (PostgreSQL) and EC2 #3 (Consumer + Trino)
# Separated from Kafka subnet for network segmentation best practice1
variable "public_subnet_2_cidr" {
  description = "CIDR block for public subnet 2 - hosts PostgreSQL and Consumer EC2s"
  type        = string
  default     = "10.0.2.0/24"
}