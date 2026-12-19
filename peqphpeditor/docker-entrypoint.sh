#!/bin/bash
set -e

LOG_DIR="/var/www/html/logs"
SCHEMA_FILE="/var/www/html/sql/schema.sql"

# Database connection settings
DB_HOST="${DB_HOST:-mariadb}"
DB_PORT="${DB_PORT:-3306}"
DB_USER="${DB_USER:-eqemu}"
DB_NAME="${DB_NAME:-peq}"

echo "Starting PEQ PHP Editor..."

#############################################
# Verify log volume
#############################################

if [ ! -d "$LOG_DIR" ]; then
    echo "ERROR: Log directory does not exist: $LOG_DIR"
    exit 1
fi

if ! grep -qsE "[[:space:]]${LOG_DIR}[[:space:]]" /proc/mounts; then
    echo "ERROR: Required log volume is not mounted at $LOG_DIR"
    exit 1
fi

if [ ! -w "$LOG_DIR" ]; then
    echo "ERROR: Log directory is not writable: $LOG_DIR"
    exit 1
fi

echo "Log volume verified: $LOG_DIR"

#############################################
# Verify schema file
#############################################

if [ ! -f "$SCHEMA_FILE" ]; then
    echo "ERROR: PEQ PHP Editor schema not found: $SCHEMA_FILE"
    exit 1
fi

#############################################
# Wait for MariaDB
#############################################

echo "Waiting for MariaDB..."

DB_READY=false

for attempt in {1..60}; do
    if MYSQL_PWD="${DB_PASSWORD}" mysql \
        --protocol=TCP \
        -h "$DB_HOST" \
        -P "$DB_PORT" \
        -u "$DB_USER" \
        "$DB_NAME" \
        -Nse "SELECT 1;" >/dev/null 2>&1; then

        DB_READY=true
        break
    fi

    echo "MariaDB unavailable. Attempt $attempt/60..."
    sleep 2
done

if [ "$DB_READY" != "true" ]; then
    echo "ERROR: Unable to connect to MariaDB after 120 seconds."
    exit 1
fi

echo "MariaDB connection established."

#############################################
# Initialize PEQ PHP Editor schema
#############################################

echo "Checking PEQ PHP Editor database schema..."

TABLE_EXISTS=$(MYSQL_PWD="${DB_PASSWORD}" mysql \
    --protocol=TCP \
    -h "$DB_HOST" \
    -P "$DB_PORT" \
    -u "$DB_USER" \
    "$DB_NAME" \
    -Nse "SHOW TABLES LIKE 'peq_admin';")

if [ "$TABLE_EXISTS" = "peq_admin" ]; then
    echo "PEQ PHP Editor schema already exists. Skipping import."
else
    echo "Importing PEQ PHP Editor schema..."

    MYSQL_PWD="${DB_PASSWORD}" mysql \
        --protocol=TCP \
        -h "$DB_HOST" \
        -P "$DB_PORT" \
        -u "$DB_USER" \
        "$DB_NAME" < "$SCHEMA_FILE"

    echo "PEQ PHP Editor schema imported successfully."
fi

#############################################
# Start Apache
#############################################

echo "Starting Apache..."

exec "$@"
