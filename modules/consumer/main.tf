# ============================================================
# CONSUMER MODULE - MAIN
# ============================================================ 
# Launches an EC2 instance that runs
# the Python consumer service and Trino query engine
# The Python consumer reads CDC events from Kafka
# and writes them to S3 Tables in Iceberg format
# Trino is used to query S3 Tables and verify data landed correctly

# Reuse the same Ubuntu 22.04 AMI lookup as the other modules
data "aws_ami" "ubuntu" {
  most_recent = true

  # 099720109477 is Canonical's official AWS account ID
  owners = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# S3 Tables bucket where CDC data will be stored in Iceberg format
# This is the main data store for our pipeline
resource "aws_s3tables_table_bucket" "main" {
  name = "${var.project_name}-table-bucket"
}

# Attach S3 Tables permissions policy to the consumer IAM role
# This gives the Consumer EC2 access to read and write to S3 Tables
# We define the policy here because we need the bucket ARN
# which is only available after the bucket is created above
resource "aws_iam_role_policy" "consumer_s3tables" {
  name = "${var.project_name}-consumer-s3tables-policy"
  role = var.consumer_role_name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3tables:*",
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:ListBucket",
          "s3:AbortMultipartUpload",
          "s3:GetBucketLocation"
        ]
        Resource = "*"
      }
    ]
  })
}

# Consumer EC2 instance
# Runs Python consumer service and Trino
resource "aws_instance" "consumer" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [var.security_group_id]
  key_name               = var.key_name

  # Attach the IAM instance profile so the EC2 can access S3 Tables
  # without hardcoded credentials
  iam_instance_profile = var.instance_profile_name

  # 30GB for Python packages, Trino installation and temp data
  root_block_device {
    volume_size = 30
    volume_type = "gp3"
  }

  # Runs user_data.sh automatically on first boot with the required variables
  user_data = base64encode(templatefile("${path.module}/user_data.sh", {
    kafka_private_ip         = var.kafka_private_ip
    aws_region               = var.aws_region
    s3tables_bucket_arn      = aws_s3tables_table_bucket.main.arn
    s3tables_bucket_name     = aws_s3tables_table_bucket.main.name
  }))

  # Make sure the S3 Tables bucket and IAM policy exist before creating the EC2
  depends_on = [
    aws_s3tables_table_bucket.main,
    aws_iam_role_policy.consumer_s3tables
  ]

  tags = {
    Name = "${var.project_name}-consumer-ec2"
  }
}

