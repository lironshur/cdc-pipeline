
# ============================================================
# CONSUMER MODULE - OUTPUTS
# ============================================================
# Public IP of the Consumer EC2
# Used to access Trino UI at http://<public-ip>:8080
# Screenshot of Trino query is a required deliverable
output "consumer_public_ip" {
  description = "Public IP address of the Consumer EC2"
  value       = aws_instance.consumer.public_ip
}

# Private IP of the Consumer EC2
# Used for debugging and monitoring
output "consumer_private_ip" {
  description = "Private IP address of the Consumer EC2"
  value       = aws_instance.consumer.private_ip
}

# S3 Tables bucket ARN
# Used for reference and debugging
output "s3tables_bucket_arn" {
  description = "ARN of the S3 Tables bucket"
  value       = aws_s3tables_table_bucket.main.arn
}

# S3 Tables bucket name
# Used for reference and debugging
output "s3tables_bucket_name" {
  description = "Name of the S3 Tables bucket"
  value       = aws_s3tables_table_bucket.main.name
}