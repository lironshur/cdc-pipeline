#!/bin/bash
# This script runs automatically on first boot of the Kafka EC2
# It installs and configures Confluent Platform Community Edition
# and deploys the Debezium connector to stream CDC changes from PostgreSQL
# Logs are written to /var/log/user_data.log for debugging

exec > /var/log/user_data.log 2>&1
set -e

echo "Starting Kafka setup..."

# Add 2GB swap space to prevent out of memory issues
# All Confluent services together need more than 2GB RAM
# Swap prevents the EC2 from freezing when memory is tight
fallocate -l 2G /swapfile
chmod 600 /swapfile
mkswap /swapfile
swapon /swapfile

# Make swap permanent across reboots
echo '/swapfile none swap sw 0 0' >> /etc/fstab

echo "Swap space added"

# Update package list and install basic dependencies
apt-get update -y
apt-get install -y curl wget gnupg2 software-properties-common

# Install Java 17 - required by all Confluent Platform components
echo "Installing Java 17..."
apt-get install -y openjdk-17-jdk
java -version
echo "Java installed successfully"

# Install Confluent Platform Community Edition
echo "Installing Confluent Platform..."

# Step 1 - download and trust Confluent's official signing key
curl -fsSL https://packages.confluent.io/deb/7.5/archive.key | gpg --dearmor -o /etc/apt/trusted.gpg.d/confluent.gpg

# Step 2 - add Confluent's official repo to Ubuntu's package sources
echo "deb [signed-by=/etc/apt/trusted.gpg.d/confluent.gpg] https://packages.confluent.io/deb/7.5 stable main" > /etc/apt/sources.list.d/confluent.list

# Step 3 - update package list and install Confluent Platform
apt-get update -y
apt-get install -y confluent-platform

echo "Confluent Platform installed successfully"

echo "Reducing JVM heap sizes to fit in 2GB RAM + 2GB swap..."

# Default heap sizes are too large for t3.small
# Reducing them allows all services to run simultaneously
sed -i 's/export KAFKA_HEAP_OPTS="-Xmx1G -Xms1G"/export KAFKA_HEAP_OPTS="-Xmx512m -Xms256m"/' /usr/bin/kafka-server-start
sed -i 's/export KAFKA_HEAP_OPTS="-Xmx512M -Xms512M"/export KAFKA_HEAP_OPTS="-Xmx256m -Xms128m"/' /usr/bin/zookeeper-server-start
sed -i 's/export KAFKA_HEAP_OPTS="-Xms256M -Xmx2G"/export KAFKA_HEAP_OPTS="-Xmx256m -Xms128m"/' /usr/bin/schema-registry-start
sed -i 's/export KAFKA_HEAP_OPTS="-Xms256M -Xmx2G"/export KAFKA_HEAP_OPTS="-Xmx256m -Xms128m"/' /usr/bin/connect-distributed

echo "Configuring Kafka..."

# Get the private IP of this EC2 from AWS metadata service
# Used to configure Kafka advertised listeners so other services can connect
PRIVATE_IP=$(curl -s http://169.254.169.254/latest/meta-data/local-ipv4)
echo "This EC2 private IP is: $PRIVATE_IP"

KAFKA_CONFIG="/etc/kafka/server.properties"

# Set the broker ID
sed -i "s/#broker.id=0/broker.id=1/" $KAFKA_CONFIG

# Set the advertised listeners using the private IP
# so other EC2s inside the VPC can connect to Kafka
sed -i "s/#advertised.listeners=PLAINTEXT:\/\/your.host.name:9092/advertised.listeners=PLAINTEXT:\/\/$PRIVATE_IP:9092/" $KAFKA_CONFIG

# Set Kafka log directory
sed -i "s|log.dirs=/tmp/kafka-logs|log.dirs=/var/lib/kafka/data|" $KAFKA_CONFIG

# Create Kafka log directory with correct permissions
# cp-kafka is the user that Confluent services run as
mkdir -p /var/lib/kafka/data
chown -R cp-kafka:confluent /var/lib/kafka/data
chmod -R 755 /var/lib/kafka/data

# Start Zookeeper first - Kafka depends on it for cluster coordination
echo "Starting Zookeeper..."
systemctl start confluent-zookeeper
systemctl enable confluent-zookeeper
sleep 10

# Start Kafka broker - service name is confluent-server not confluent-kafka
echo "Starting Kafka broker..."
systemctl start confluent-server
systemctl enable confluent-server
sleep 15

echo "Configuring Schema Registry..."

SCHEMA_REGISTRY_CONFIG="/etc/schema-registry/schema-registry.properties"

sed -i "s|kafkastore.bootstrap.servers=PLAINTEXT://localhost:9092|kafkastore.bootstrap.servers=PLAINTEXT://$PRIVATE_IP:9092|" $SCHEMA_REGISTRY_CONFIG
sed -i "s|#host.name=|host.name=$PRIVATE_IP|" $SCHEMA_REGISTRY_CONFIG

echo "Starting Schema Registry..."
systemctl start confluent-schema-registry
systemctl enable confluent-schema-registry
sleep 10

echo "Configuring Kafka Connect..."

CONNECT_CONFIG="/etc/kafka/connect-distributed.properties"

sed -i "s|bootstrap.servers=localhost:9092|bootstrap.servers=$PRIVATE_IP:9092|" $CONNECT_CONFIG
sed -i "s|#key.converter.schema.registry.url=http://localhost:8081|key.converter.schema.registry.url=http://$PRIVATE_IP:8081|" $CONNECT_CONFIG
sed -i "s|#value.converter.schema.registry.url=http://localhost:8081|value.converter.schema.registry.url=http://$PRIVATE_IP:8081|" $CONNECT_CONFIG
sed -i "s|#plugin.path=|plugin.path=/usr/share/java,/usr/share/confluent-hub-components|" $CONNECT_CONFIG

echo "Starting Kafka Connect..."
systemctl start confluent-kafka-connect
systemctl enable confluent-kafka-connect
sleep 15

echo "Installing Debezium PostgreSQL connector..."

# Confluent Hub downloads and installs the Debezium connector plugin
confluent-hub install --no-prompt debezium/debezium-connector-postgresql:latest

# Restart Kafka Connect so it picks up the new Debezium plugin
systemctl restart confluent-kafka-connect

# Wait for Kafka Connect REST API to be ready
echo "Waiting for Kafka Connect to be ready..."
until curl -s http://localhost:8083/connectors > /dev/null; do
  echo "Kafka Connect not ready yet, retrying in 10 seconds..."
  sleep 10
done

echo "Kafka Connect is ready"

# Create the cdc.orders topic
# Debezium will actually create cdc.public.orders automatically
# but we create cdc.orders as well for reference
echo "Creating Kafka topic..."
kafka-topics --create \
  --bootstrap-server $PRIVATE_IP:9092 \
  --topic cdc.orders \
  --partitions 1 \
  --replication-factor 1

echo "Deploying Debezium connector..."

# Deploy Debezium connector via Kafka Connect REST API
# Debezium reads CDC changes from PostgreSQL and streams them to Kafka
# The topic will be cdc.public.orders (prefix.schema.table format)
curl -X POST http://localhost:8083/connectors \
  -H "Content-Type: application/json" \
  -d '{
    "name": "debezium-orders-connector",
    "config": {
      "connector.class": "io.debezium.connector.postgresql.PostgresConnector",
      "database.hostname": "${database_private_ip}",
      "database.port": "5432",
      "database.user": "debezium",
      "database.password": "${debezium_db_password}",
      "database.dbname": "orders_db",
      "topic.prefix": "cdc",
      "table.include.list": "public.orders",
      "plugin.name": "pgoutput",
      "slot.name": "debezium_slot",
      "publication.name": "debezium_publication",
      "transforms": "unwrap",
      "transforms.unwrap.type": "io.debezium.transforms.ExtractNewRecordState",
      "transforms.unwrap.add.fields": "op,source.ts_ms",
      "transforms.unwrap.delete.handling.mode": "rewrite"
    }
  }'

echo "Verifying Debezium connector status..."
sleep 5
curl -s http://localhost:8083/connectors/debezium-orders-connector/status

echo "Kafka setup complete!"