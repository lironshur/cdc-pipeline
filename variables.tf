
# ============================================
# Root-level variables for the entire project
# These variables can be used by any module
# ============================================

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
  default     = "cdc-pipeline"
}

# Using region us-east-1 because S3 Tables is only available in select regions
variable "aws_region" {
  description = "AWS region to deploy resources"
  type        = string
  default     = "us-east-1"
}

# Terraform will prompt for this parameter at runtime
# so the password value will never appear in any file or terraform output
variable "debezium_db_password" {
  description = "Password for the Debezium PostgreSQL user"
  type        = string
  sensitive   = true # hides the value in terraform plan/apply output
}

# SSH key pair name for EC2 access
variable "key_name" {
  description = "Name of the SSH key pair for EC2 access"
  type        = string
  default     = "cdc-pipeline-key"
}