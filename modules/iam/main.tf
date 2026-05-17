# ============================================================
# IAM MODULE - MAIN
# ============================================================
# Including 1 roles creation:
# Consumer role - needs access to S3 Tables for writing data
# Createing IAM role so the consumer EC2 instance can access S3 without hardcoded credentials

# A policy document that will be attached to the Consumer role
data "aws_iam_policy_document" "ec2_assume_role" {
  statement {
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"] # Allow EC2 instances to assume this role
    }

    actions = ["sts:AssumeRole"]
  }
}

# IAM role for the Consumer EC2
# Permissions will be attached in the consumer module
# where the S3 Tables bucket ARN is available
resource "aws_iam_role" "consumer" {
  name = "${var.project_name}-consumer-role"

  # Defines who can assume this role- EC2 instances
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json # Useing the policy document defined in the previous block

  tags = {
    Name = "${var.project_name}-consumer-role"
  }
}

# Instance profile - wraps the IAM role so EC2 can use it
# This profile will be attached to the Consumer EC2 in the consumer module
resource "aws_iam_instance_profile" "consumer" {
  name = "${var.project_name}-consumer-profile"
  role = aws_iam_role.consumer.name
}
