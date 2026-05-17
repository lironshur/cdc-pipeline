#!/bin/bash
# This script runs automatically on first boot of the Consumer EC2
# It installs the Python consumer service that reads CDC events from Kafka
# and writes them to S3 Tables in Iceberg format
# Logs are written to /var/log/user_data.log for debugging

exec > /var/log/user_data.log 2>&1
set -e

echo "Starting consumer setup..."

# Add 2GB swap space to prevent out of memory issues
fallocate -l 2G /swapfile
chmod 600 /swapfile
mkswap /swapfile
swapon /swapfile
echo '/swapfile none swap sw 0 0' >> /etc/fstab
echo "Swap space added"

# Update package list and install basic dependencies
apt-get update -y
apt-get install -y curl wget gnupg2 software-properties-common

# Install Java 17 - required by Trino
echo "Installing Java 17..."
apt-get install -y openjdk-17-jdk
java -version
echo "Java installed successfully"

# Create symlink so 'python' command works
# Ubuntu 22.04 only has python3 by default
ln -s /usr/bin/python3 /usr/bin/python

# Install Python 3 and pip
echo "Installing Python..."
apt-get install -y python3 python3-pip python3-venv
python3 --version
echo "Python installed successfully"

# Install Python packages needed by the consumer service
echo "Installing Python packages..."
pip3 install kafka-python pyiceberg pyarrow boto3 pandas
echo "Python packages installed successfully"

echo "Creating Python consumer script..."

mkdir -p /opt/consumer

cat > /opt/consumer/consumer.py << 'PYEOF'
import json
import logging
import time
import base64
import decimal
from datetime import datetime
from kafka import KafkaConsumer
from pyiceberg.catalog import load_catalog
from pyiceberg.schema import Schema
from pyiceberg.types import (
    NestedField, IntegerType, StringType,
    DecimalType, TimestampType
)
import pyarrow as pa
import boto3
import os

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s',
    handlers=[
        logging.FileHandler('/var/log/consumer.log'),
        logging.StreamHandler()
    ]
)
logger = logging.getLogger(__name__)

KAFKA_BOOTSTRAP_SERVERS = os.environ['KAFKA_BOOTSTRAP_SERVERS']
AWS_REGION              = os.environ['AWS_REGION']
S3TABLES_BUCKET_NAME    = os.environ['S3TABLES_BUCKET_NAME']

def get_account_id():
    import urllib.request
    url = "http://169.254.169.254/latest/meta-data/iam/info"
    with urllib.request.urlopen(url) as response:
        data = json.loads(response.read())
        return data['InstanceProfileArn'].split(':')[4]

def get_catalog():
    # Connect to S3 Tables using PyIceberg
    # Credentials come from the IAM role attached to this EC2
    return load_catalog(
        "s3tables",
        **{
            "type": "rest",
            "warehouse": f"arn:aws:s3tables:{AWS_REGION}:{get_account_id()}:bucket/{S3TABLES_BUCKET_NAME}",
            "uri": f"https://s3tables.{AWS_REGION}.amazonaws.com/iceberg",
            "rest.sigv4-enabled": "true",
            "rest.signing-name": "s3tables",
            "rest.signing-region": AWS_REGION,
        }
    )

def ensure_table_exists(catalog):
    try:
        catalog.create_namespace("cdc")
        logger.info("Created namespace: cdc")
    except Exception:
        logger.info("Namespace cdc already exists")

    try:
        schema = Schema(
            NestedField(1, "id",            IntegerType(),      required=True),
            NestedField(2, "customer_name", StringType(),       required=True),
            NestedField(3, "amount",        DecimalType(10, 2), required=True),
            NestedField(4, "status",        StringType(),       required=True),
            NestedField(5, "created_at",    TimestampType(),    required=False),
            NestedField(6, "__op",          StringType(),       required=False),
            NestedField(7, "__source_ts",   TimestampType(),    required=False),
        )
        catalog.create_table("cdc.orders", schema)
        logger.info("Created table: cdc.orders")
    except Exception:
        logger.info("Table cdc.orders already exists")

def process_message(msg, table):
    try:
        raw = json.loads(msg.value.decode('utf-8'))

        # Kafka message has two parts: schema and payload
        # we only need the payload which contains the actual data
        data = raw.get('payload', raw)

        # amount is base64 encoded decimal - decode it
        amount_bytes = base64.b64decode(data.get('amount'))
        amount_int = int.from_bytes(amount_bytes, byteorder='big', signed=True)
        amount = decimal.Decimal(amount_int) / decimal.Decimal('100')

        # created_at is a microsecond timestamp - convert to datetime
        created_at_us = data.get('created_at')
        created_at = datetime.utcfromtimestamp(created_at_us / 1_000_000) if created_at_us else None

        # __source_ts_ms is a millisecond timestamp - convert to datetime
        source_ts_ms = data.get('__source_ts_ms')
        source_ts = datetime.utcfromtimestamp(source_ts_ms / 1_000) if source_ts_ms else None

        record = pa.table({
            "id":            pa.array([data.get("id")],            type=pa.int32()),
            "customer_name": pa.array([data.get("customer_name")], type=pa.string()),
            "amount":        pa.array([amount],                     type=pa.decimal128(10, 2)),
            "status":        pa.array([data.get("status")],        type=pa.string()),
            "created_at":    pa.array([created_at],                type=pa.timestamp('us')),
            "__op":          pa.array([data.get("__op")],          type=pa.string()),
            "__source_ts":   pa.array([source_ts],                 type=pa.timestamp('us')),
        }, schema=pa.schema([
            pa.field("id",            pa.int32(),          nullable=False),
            pa.field("customer_name", pa.string(),          nullable=False),
            pa.field("amount",        pa.decimal128(10,2),  nullable=False),
            pa.field("status",        pa.string(),          nullable=False),
            pa.field("created_at",    pa.timestamp('us'),   nullable=True),
            pa.field("__op",          pa.string(),          nullable=True),
            pa.field("__source_ts",   pa.timestamp('us'),   nullable=True),
        ]))

        table.append(record)
        logger.info(f"Written record to S3 Tables: id={data.get('id')} op={data.get('__op')}")

    except Exception as e:
        logger.error(f"Error processing message: {e}")

def main():
    logger.info("Starting CDC consumer...")

    catalog = get_catalog()
    ensure_table_exists(catalog)
    table = catalog.load_table("cdc.orders")

    # Connect to Kafka and read from cdc.public.orders topic
    # Debezium creates topics in format: prefix.schema.table
    consumer = KafkaConsumer(
        'cdc.public.orders',
        bootstrap_servers=KAFKA_BOOTSTRAP_SERVERS,
        group_id='cdc-consumer-group',
        auto_offset_reset='earliest',
        enable_auto_commit=True,
        value_deserializer=lambda x: x
    )

    logger.info("Connected to Kafka, waiting for messages...")

    for msg in consumer:
        process_message(msg, table)

if __name__ == '__main__':
    main()
PYEOF

echo "Python consumer script created successfully"

echo "Creating systemd service for the consumer..."

cat > /etc/systemd/system/cdc-consumer.service << EOF
[Unit]
Description=CDC Kafka to S3 Tables Consumer
After=network.target

[Service]
Type=simple
User=root
Environment=KAFKA_BOOTSTRAP_SERVERS=${kafka_private_ip}:9092
Environment=AWS_REGION=${aws_region}
Environment=S3TABLES_BUCKET_NAME=${s3tables_bucket_name}
ExecStart=/usr/bin/python3 /opt/consumer/consumer.py
Restart=always
RestartSec=10
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable cdc-consumer
systemctl start cdc-consumer

echo "Consumer service started successfully"
echo "Consumer setup complete!"