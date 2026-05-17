# ============================================================
# KAFKA MODULE - MAIN
# ============================================================
# launches a Confluent Platform EC2 instance
# Runs Kafka broker, Schema Registry, Kafka Connect and Control Center
# Debezium connector is deployed automatically via user_data on first boot

# Configuring data for the ETC2 instance creation
data "aws_ami" "ubuntu" {
  most_recent = true
  owners = ["099720109477"] # Official AWS account ID of Ubu

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# Kafka EC2 instance
# Runs all Confluent Platform components
# t3.xlarge is the minimum size to run all components without memory issues
resource "aws_instance" "kafka" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [var.security_group_id]
  key_name               = var.key_name

  # 30GB for Confluent Platform installation and Kafka logs
  root_block_device {
    volume_size = 30
    volume_type = "gp3"
  }

  # Runs user_data.sh automatically on first boot with the required variables
  user_data = base64encode(templatefile("${path.module}/user_data.sh", {
    database_private_ip  = var.database_private_ip
    debezium_db_password = var.debezium_db_password
  }))

  tags = {
    Name = "${var.project_name}-kafka-ec2"
  }
}