# ============================================================
# NETWORKING MODULE - MAIN
# This file creates all network resources on AWS
# ============================================================


# VPC
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true # For EC2s to get readable DNS names
  enable_dns_support   = true # Required for DNS resolution to work inside VPC

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

# INTERNET GATEWAY (IGW)
# Acts as a bridge between the VPC and the internet
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id # Attach the IGW to the VPC

  tags = {
    Name = "${var.project_name}-igw"
  }
}

# PUBLIC SUBNET 1
# Hosts EC2 #1 — Kafka + Confluent Platform
resource "aws_subnet" "public_1" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_1_cidr # 10.0.1.0/24
  availability_zone       = "${var.aws_region}a"     # us-east-1a
  map_public_ip_on_launch = true                     # Give every EC2 a public IP address

  tags = {
    Name = "${var.project_name}-public-subnet-1"
  }
}

# PUBLIC SUBNET 2
# Hosts EC2 #2 (PostgreSQL) and EC2 #3 (Consumer + Trino)
resource "aws_subnet" "public_2" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_2_cidr # 10.0.2.0/24
  availability_zone       = "${var.aws_region}a"     # Same AZ as subnet 1 to avoid cross-AZ latency
  map_public_ip_on_launch = true                     # Give every EC2 a public IP address

  tags = {
    Name = "${var.project_name}-public-subnet-2"
  }
}

# ROUTE TABLE
# Contains rules that determine where network traffic is directed
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"                  # Match all traffic
    gateway_id = aws_internet_gateway.main.id # Send it to the IGW
  }

  tags = {
    Name = "${var.project_name}-public-rt"
  }
}

# ROUTE TABLE ASSOCIATIONS
# Associate route table with subnet 1 (Kafka)
resource "aws_route_table_association" "public_1" {
  subnet_id      = aws_subnet.public_1.id
  route_table_id = aws_route_table.public.id
}

# Associate route table with subnet 2 (PostgreSQL + Consumer)
resource "aws_route_table_association" "public_2" {
  subnet_id      = aws_subnet.public_2.id
  route_table_id = aws_route_table.public.id
}

# SECURITY GROUP - KAFKA EC2 (#1)
# Defines firewall rules for kafaka EC2 instance 
resource "aws_security_group" "kafka" {
  name        = "${var.project_name}-kafka-sg"
  description = "Security group for Confluent Platform EC2"
  vpc_id      = aws_vpc.main.id

  # SSH - open to all IPs for portability
  # In production this should be restricted to a specific IP
  # or use AWS Systems Manager Session Manager instead
  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Kafka broker - only accessible from within VPC
  # Only Consumer EC2 and Database EC2 need to reach Kafka
  ingress {
    description = "Kafka broker"
    from_port   = 9092
    to_port     = 9092
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr] # Only from within VPC (10.0.0.0/16)
  }

  # Schema Registry - only accessible from within VPC
  # Used by Kafka Connect to register message schemas
  ingress {
    description = "Schema Registry"
    from_port   = 8081
    to_port     = 8081
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  # Kafka Connect REST API - only accessible from within VPC
  # Used to deploy Debezium connector via REST calls
  ingress {
    description = "Kafka Connect REST API"
    from_port   = 8083
    to_port     = 8083
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  # Confluent Control Center UI - open to all for portability
  # This is the web UI for monitoring the pipeline
  # Bonus deliverable in the assignment
  ingress {
    description = "Confluent Control Center"
    from_port   = 9021
    to_port     = 9021
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Allow all outbound traffic
  # EC2 needs to download packages, connect to AWS services etc.
  # protocol = "-1" means all protocols (TCP, UDP, ICMP etc.)
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-kafka-sg"
  }
}

# SECURITY GROUP - DATABASE EC2 (#2)
# PostgreSQL should NOT be exposed to the internet
# Only EC2s inside the VPC can connect to it:
# - Kafka Connect (Debezium) reads CDC changes from it
# - Consumer EC2 does NOT connect to DB directly
# This follows least privilege principle, only open what is absolutely necessary
resource "aws_security_group" "database" {
  name        = "${var.project_name}-database-sg"
  description = "Security group for PostgreSQL EC2"
  vpc_id      = aws_vpc.main.id

  # SSH - open to all IPs for portability
  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # PostgreSQL - only accessible from within VPC
  # Debezium connector running on Kafka EC2 connects here
  # to read CDC changes from the orders table
  ingress {
    description = "PostgreSQL from VPC"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  # Allow all outbound traffic
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-database-sg"
  }
}

# # SECURITY GROUP - CONSUMER EC2 (#3) 
# This instance runs the Python consumer service and Trino
# It writes to S3 Tables via IAM role, No extra inbound ports needed for that
# It Connects out to Kafka on port 9092 - that rule is on the Kafka SG
resource "aws_security_group" "consumer" {
  name        = "${var.project_name}-consumer-sg"
  description = "Security group for Python consumer and Trino EC2"
  vpc_id      = aws_vpc.main.id

  # SSH - open to all IPs for portability
  # In production this should be restricted to a specific IP
  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Trino web UI - used to query S3 Tables and verify data is in the expected format
  ingress {
    description = "Trino UI"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Allow all outbound traffic
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-consumer-sg"
  }
}

# VPC Endpoint for S3
# Without this, traffic from EC2 to S3 goes over the public internet
# With this, traffic stays inside the AWS private network
# More secure and faster - no public internet involved
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.main.id
  service_name      = "com.amazonaws.${var.aws_region}.s3"
  vpc_endpoint_type = "Gateway"

  # Attach the endpoint to the route table
  # This automatically adds a route for S3 traffic, so it goes through the endpoint instead of the internet gateway
  route_table_ids = [aws_route_table.public.id]

  tags = {
    Name = "${var.project_name}-s3-endpoint"
  }
}

