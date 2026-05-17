# Configuring Terraform 
terraform {

  required_version = ">= 1.6"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.97.0"
    }
  }

  # Storing terraform.tfstate remotely in S3 bucket 
  backend "s3" {
    key          = "dataops/terraform.tfstate"
    region       = "us-east-1"
    use_lockfile = true # Preventing two people running terraform apply 
  }
}

# Configuring AWS provider
provider "aws" {
  region = var.aws_region

  # Adding these tags to track the resources that created by Terraform
  default_tags {
    tags = {
      Project   = "cdc-pipeline" # What project this belongs to
      ManagedBy = "terraform"          # Reminding not to edit manually
    }
  }
}