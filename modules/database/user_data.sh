#!/bin/bash
# This script runs automatically on first boot of the PostgreSQL EC2
# It installs and configures everything needed for CDC with Debezium
# Logs are written to /var/log/user_data.log for debugging

exec > /var/log/user_data.log 2>&1
set -e

echo "Starting database setup..."

# Update package list and install basic tools
apt-get update -y
apt-get install -y curl wget gnupg2 lsb-release

# Install PostgreSQL 15
# Ubuntu's built-in repo only ships with PostgreSQL 14
# so we add PostgreSQL's official repo to get version 15
echo "Installing PostgreSQL 15..."

# Download and trust PostgreSQL's official signing key
curl -fsSL https://www.postgresql.org/media/keys/ACCC4CF8.asc | gpg --dearmor -o /etc/apt/trusted.gpg.d/postgresql.gpg

# Add PostgreSQL's official repo to Ubuntu's package sources
echo "deb [signed-by=/etc/apt/trusted.gpg.d/postgresql.gpg] http://apt.postgresql.org/pub/repos/apt $(lsb_release -cs)-pgdg main" > /etc/apt/sources.list.d/pgdg.list

# Update package list and install PostgreSQL 15
apt-get update -y
apt-get install -y postgresql-15

echo "PostgreSQL installed successfully"

echo "Configuring PostgreSQL for CDC..."

PG_CONF="/etc/postgresql/15/main/postgresql.conf"
PG_HBA="/etc/postgresql/15/main/pg_hba.conf"

# Enable logical replication
# Without this PostgreSQL WAL logs dont contain enough detail for Debezium
sed -i "s/#wal_level = replica/wal_level = logical/" $PG_CONF

# Allow PostgreSQL to listen on all network interfaces
# Without this Debezium on the Kafka EC2 cannot connect to PostgreSQL
sed -i "s/#listen_addresses = 'localhost'/listen_addresses = '*'/" $PG_CONF

# Replication slots act as bookmarks in the WAL log
# They make sure PostgreSQL keeps WAL changes until Debezium reads them
sed -i "s/#max_replication_slots = 10/max_replication_slots = 10/" $PG_CONF

# WAL senders are PostgreSQL processes that stream WAL changes to Debezium
# One WAL sender is needed per replication connection
sed -i "s/#max_wal_senders = 10/max_wal_senders = 10/" $PG_CONF

# Allow Debezium running on the Kafka EC2 to connect for WAL streaming
# restricted to VPC only
echo "host    replication     debezium        10.0.0.0/16     scram-sha-256" >> $PG_HBA

# Allow Debezium running on the Kafka EC2 to connect for schema queries
# restricted to VPC only
echo "host    all             debezium        10.0.0.0/16     scram-sha-256" >> $PG_HBA

systemctl restart postgresql@15-main

echo "PostgreSQL CDC configuration done"

echo "Creating database, user and orders table..."

sudo -u postgres psql << EOF

-- Create the database where our orders data will live
CREATE DATABASE orders_db;

-- Create a dedicated user for Debezium with replication privileges
CREATE USER debezium WITH PASSWORD '${debezium_db_password}' REPLICATION LOGIN;

-- Connect to orders_db to create the table and grant permissions
\c orders_db

-- Grant Debezium user permission to connect to the database
GRANT CONNECT ON DATABASE orders_db TO debezium;

-- Grant Debezium user permission to read all tables
GRANT USAGE ON SCHEMA public TO debezium;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO debezium;

-- Make sure Debezium gets SELECT permission on future tables too
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO debezium;

-- Create the orders table with all columns required by the assignment
CREATE TABLE orders (
    id            SERIAL PRIMARY KEY,
    customer_name VARCHAR(255) NOT NULL,
    amount        DECIMAL(10,2) NOT NULL,
    status        VARCHAR(50) NOT NULL,
    created_at    TIMESTAMP DEFAULT NOW()
);

-- Grant Debezium permission to read the orders table
GRANT SELECT ON orders TO debezium;

-- Create replication slot for Debezium
-- This ensures no WAL changes are lost even if Debezium is temporarily down
SELECT pg_create_logical_replication_slot('debezium_slot', 'pgoutput');

-- Create publication so Debezium knows which tables to monitor for changes
CREATE PUBLICATION debezium_publication FOR TABLE orders;

EOF

echo "Database setup complete!"