# ============================================================
# DATABASE MODULE - MAIN
# ============================================================
# This module launches a PostgreSQL EC2 instance
# with CDC enabled and Debezium connector deployed
#
# Everything is automated via user_data script on first boot
# no manual SSH steps needed after terraform apply

# Configuring data for the ETC2 instance creation
data "aws_ami" "ubuntu" {
  most_recent = true 
  owners      = ["099720109477"] # Official AWS account ID of Ubu

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# PostgreSQL EC2 instance creation
# Runs PostgreSQL with CDC enabled and Debezium connector
# Confguring PostgreSQL automatically via user_data on first boot
resource "aws_instance" "database" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [var.security_group_id]
  key_name               = var.key_name

  # 20GB is enough for PostgreSQL data and WAL logs
  root_block_device {
    volume_size = 20
    volume_type = "gp3"
  }

  # Running user_data.sh automatically on first boot with the required variables
  user_data = base64encode(templatefile("${path.module}/user_data.sh", {
    debezium_db_password = var.debezium_db_password
  }))

  tags = {
    Name = "${var.project_name}-database-ec2"
  }
}