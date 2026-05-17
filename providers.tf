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
    bucket       = "dataops-terraform-state-582520650274" # A pre-created bucket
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
      Project   = "dataops-assignment" # What project this belongs to
      ManagedBy = "terraform"          # Reminding not to edit manually
    }
  }
}