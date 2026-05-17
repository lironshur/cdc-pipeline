# ============================================================
# IAM MODULE - OUTPIUTS
# ============================================================

# The instance profile name is needed by the consumer module
# to attach it to the Consumer EC2 instance
output "consumer_instance_profile_name" {
  description = "Instance profile name for the Consumer EC2"
  value       = aws_iam_instance_profile.consumer.name
}

# The consumer role name is needed by the consumer module
# to attach the S3 Tables permissions policy to it
# The policy is defined there because it needs the S3 Tables bucket ARN
output "consumer_role_name" {
  description = "IAM role name for the Consumer EC2"
  value       = aws_iam_role.consumer.name
}