# ==============================
# MAIN TERRAFORM CONFIGURATION
# ==============================
# Root module - connects all child modules together
# This is the entry point for the entire infrastructure
# Run "terraform apply" from this directory to deploy everything\

module "networking" {
  source       = "./modules/networking"
  project_name = var.project_name
  aws_region   = var.aws_region
}

module "iam" {
  source       = "./modules/iam"
  project_name = var.project_name
}

module "database" {
  source       = "./modules/database"
  project_name = var.project_name

  # Networking outputs
  subnet_id         = module.networking.public_subnet_2_id
  security_group_id = module.networking.database_security_group_id

  # Sensitive variables - Terraform prompts for this at runtime
  debezium_db_password = var.debezium_db_password
  key_name = var.key_name
}

module "kafka" {
  source       = "./modules/kafka"
  project_name = var.project_name

  # Networking outputs
  subnet_id         = module.networking.public_subnet_1_id
  security_group_id = module.networking.kafka_security_group_id

  # Database outputs - Debezium needs PostgreSQL private IP
  database_private_ip = module.database.database_private_ip

  # Sensitive variables
  debezium_db_password = var.debezium_db_password
  key_name = var.key_name

}

module "consumer" {
  source       = "./modules/consumer"
  project_name = var.project_name
  aws_region   = var.aws_region

  # Networking outputs
  subnet_id         = module.networking.public_subnet_2_id
  security_group_id = module.networking.consumer_security_group_id

  # Kafka outputs - consumer needs Kafka private IP
  kafka_private_ip = module.kafka.kafka_private_ip

  # IAM outputs - consumer needs instance profile and role
  instance_profile_name = module.iam.consumer_instance_profile_name
  consumer_role_name    = module.iam.consumer_role_name
  key_name = var.key_name
}