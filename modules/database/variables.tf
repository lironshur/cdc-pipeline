# ============================================================
# DATABASE MODULE - VARIABLES
# These are the inputs this module accepts
# Values are passed in from the root main.tf when calling
# ============================================================

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
}

# Subnet where the PostgreSQL EC2 will be launched
# Useing subnet 2 which is shared with the Consumer EC2
variable "subnet_id" {
  description = "Subnet ID where the database EC2 will be launched"
  type        = string
}

# Security group that controls access to this EC2
# Allows SSH on port 22 and PostgreSQL on port 5432 from VPC only
variable "security_group_id" {
  description = "Security group ID for the database EC2"
  type        = string
}

# EC2 instance type
variable "instance_type" {
  description = "EC2 instance type for the database server"
  type        = string
  default     = "t3.small" 
}

# Passowrd for the Debezium PostgreSQL user
# Terraform prompts for this parameter at runtime so the password value will never appear in any file or terraform output
# Passed in from root main.tf -> var.debezium_db_password
variable "debezium_db_password" {
  description = "Password for the Debezium PostgreSQL user"
  type        = string
  sensitive   = true
}

# SSH key pair name for EC2 access
# Passed in from root main.tf -> var.key_name
variable "key_name" {
  description = "Name of the SSH key pair for EC2 access"
  type        = string
}
