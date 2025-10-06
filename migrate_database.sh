#!/bin/bash

# Database Migration Script
# This script automates the database migration process described in migration.txt
# Usage: ./migrate_database.sh [options]

set -e  # Exit on any error

# Load configuration from .env file
if [[ -f ".env" ]]; then
    source .env
else
    echo "Error: .env file not found!"
    echo "Please copy .env.example to .env and configure your database settings."
    exit 1
fi

# Validate required environment variables
required_vars=(
    "SOURCE_DB_HOST" "SOURCE_DB_PORT" "SOURCE_DB_NAME" "SOURCE_DB_USER" "SOURCE_DB_PASSWORD"
    "TARGET_DB_HOST" "TARGET_DB_PORT" "TARGET_DB_NAME" "TARGET_DB_USER" "TARGET_DB_PASSWORD"
    "SCHEMA_OWNER" "REMOTE_SERVER" "REMOTE_PATH"
)

for var in "${required_vars[@]}"; do
    if [[ -z "${!var}" ]]; then
        echo "Error: Environment variable $var is not set in .env file"
        exit 1
    fi
done

# Set variables from .env
DB_HOST="$TARGET_DB_HOST"
DB_PORT="$TARGET_DB_PORT"
DB_NAME="$TARGET_DB_NAME"
DB_USER="$TARGET_DB_USER"
DUMP_FILE="$DUMP_FILE"
SCHEMA_OWNER="$SCHEMA_OWNER"
REMOTE_SERVER="$REMOTE_SERVER"
REMOTE_PATH="$REMOTE_PATH"
SOURCE_DB_HOST="$SOURCE_DB_HOST"
SOURCE_DB_PORT="$SOURCE_DB_PORT"
SOURCE_DB_NAME="$SOURCE_DB_NAME"
SOURCE_DB_USER="$SOURCE_DB_USER"
SKIP_TRANSFER="${SKIP_TRANSFER:-false}"

# Script variables
RESTORE_ONLY=false

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to show usage
show_usage() {
    cat << EOF
Database Migration Script

USAGE:
    ./migrate_database.sh [OPTIONS]

REQUIREMENTS:
    - .env file must exist with database configuration
    - Copy .env.example to .env and configure your settings

OPTIONS:
    --restore-only           Skip dump creation, only restore existing dump (uses DUMP_FILE from .env)
    --help                   Show this help message

NOTE:
- All database configuration is read from .env file
- Script runs automatically without requiring parameters
- Use --restore-only to test restore with existing dump file
- Set SKIP_TRANSFER=true in .env to skip file transfer if dump already exists on remote server

EXAMPLES:
    # Using .env configuration (creates dump and migrates):
    ./migrate_database.sh

    # Restore only mode (uses DUMP_FILE from .env):
    ./migrate_database.sh --restore-only

EOF
}

# Function to create dump from source database
create_dump() {
    print_status "Creating dump from source database..."

    # Generate dump filename with timestamp
    timestamp=$(date +"%Y%m%d_%H%M%S")
    DUMP_FILE="${SOURCE_DB_NAME}_${timestamp}.sql"

    print_status "Creating dump: $DUMP_FILE"
    export PGPASSWORD="$SOURCE_DB_PASSWORD"

    pg_dump -h "$SOURCE_DB_HOST" -p "$SOURCE_DB_PORT" -U "$SOURCE_DB_USER" -d "$SOURCE_DB_NAME" -f "$DUMP_FILE" || {
        print_error "Failed to create dump file."
        exit 1
    }

    print_status "Dump created successfully: $DUMP_FILE"
}

# Function to validate inputs
validate_inputs() {
    # Handle restore-only mode
    if [[ "$RESTORE_ONLY" == true ]]; then
        if [[ -z "$DUMP_FILE" ]]; then
            print_error "DUMP_FILE is required in restore-only mode."
            print_error "Please set DUMP_FILE in your .env file."
            exit 1
        fi
        if [[ ! -f "$DUMP_FILE" ]]; then
            print_error "Dump file '$DUMP_FILE' not found."
            exit 1
        fi
        print_status "Restore-only mode: Using dump file from .env: $DUMP_FILE"
    else
        # Normal mode: create dump if not provided
        if [[ -z "$DUMP_FILE" ]]; then
            create_dump
        else
            if [[ ! -f "$DUMP_FILE" ]]; then
                print_error "Dump file '$DUMP_FILE' not found."
                exit 1
            fi
        fi
    fi
}

# Function to test database connection
test_db_connection() {
    print_status "Testing database connection..."
    export PGPASSWORD="$TARGET_DB_PASSWORD"
    if psql -U "$DB_USER" -h "$DB_HOST" -p "$DB_PORT" -c "SELECT 1;" > /dev/null 2>&1; then
        print_status "Database connection successful."
    else
        print_error "Failed to connect to database. Please check your credentials and network."
        exit 1
    fi
}

# Function to recreate database
recreate_database() {
    print_status "Recreating database '$DB_NAME'..."

    # Check if database exists and drop it
    export PGPASSWORD="$TARGET_DB_PASSWORD"
    if psql -U "$DB_USER" -h "$DB_HOST" -p "$DB_PORT" -lqt | cut -d \| -f 1 | grep -qw "$DB_NAME"; then
        print_warning "Database '$DB_NAME' exists. Dropping it..."
        psql -U "$DB_USER" -h "$DB_HOST" -p "$DB_PORT" -c "DROP DATABASE $DB_NAME;" || {
            print_error "Failed to drop database. Please ensure there are no active connections."
            exit 1
        }
    fi

    # Create new database
    psql -U "$DB_USER" -h "$DB_HOST" -p "$DB_PORT" -c "CREATE DATABASE $DB_NAME;" || {
        print_error "Failed to create database."
        exit 1
    }

    print_status "Database '$DB_NAME' recreated successfully."
}

# Function to transfer dump file
transfer_dump_file() {
    # Skip transfer for restore-only mode since we restore directly from local
    if [[ "$RESTORE_ONLY" == true ]]; then
        print_status "Restore-only mode: Restoring directly from local file."
        print_status "Local dump file: $DUMP_FILE"
        return 0
    fi

    # Extract filename from path
    filename=$(basename "$DUMP_FILE")
    REMOTE_DUMP_FILE="$REMOTE_PATH/$filename"

    # Skip transfer if configured
    if [[ "$SKIP_TRANSFER" == true ]]; then
        print_status "SKIP_TRANSFER is enabled. Assuming dump file exists on remote server."
        print_status "Remote file path: $REMOTE_SERVER:$REMOTE_DUMP_FILE"
        return 0
    fi

    print_status "Checking if dump file exists on remote server..."

    # Check if file already exists on remote server
    if ssh "$REMOTE_SERVER" "test -f $REMOTE_DUMP_FILE" 2>/dev/null; then
        print_status "Dump file already exists on remote server: $REMOTE_SERVER:$REMOTE_DUMP_FILE"
        print_status "Skipping file transfer."

        # Verify file integrity by checking size
        local_size=$(stat -c%s "$DUMP_FILE" 2>/dev/null || stat -f%z "$DUMP_FILE" 2>/dev/null)
        remote_size=$(ssh "$REMOTE_SERVER" "stat -c%s $REMOTE_DUMP_FILE 2>/dev/null || stat -f%z $REMOTE_DUMP_FILE 2>/dev/null" 2>/dev/null || echo "0")

        if [[ "$local_size" == "$remote_size" && "$local_size" != "0" ]]; then
            print_status "File sizes match (local: $local_size bytes, remote: $remote_size bytes)"
            return 0
        else
            print_warning "File sizes differ or could not verify (local: $local_size, remote: $remote_size)"
            print_status "Transferring file to ensure integrity..."
        fi
    fi

    # Transfer file if it doesn't exist or sizes don't match
    print_status "Transferring dump file to remote server..."

    # Create remote directory if it doesn't exist
    ssh "$REMOTE_SERVER" "mkdir -p $REMOTE_PATH" 2>/dev/null || true

    scp "$DUMP_FILE" "$REMOTE_SERVER:$REMOTE_PATH/" || {
        print_error "Failed to transfer dump file. Please check SSH connectivity and permissions."
        exit 1
    }

    print_status "Dump file transferred to $REMOTE_SERVER:$REMOTE_DUMP_FILE"
}

# Function to restore database
restore_database() {
    print_status "Restoring database from dump file..."

    # Restore directly from local machine
    export PGPASSWORD="$TARGET_DB_PASSWORD"
    psql -U "$TARGET_DB_USER" -h "$TARGET_DB_HOST" -p "$TARGET_DB_PORT" -d "$TARGET_DB_NAME" < "$DUMP_FILE" || {
        print_error "Failed to restore database."
        exit 1
    }

    print_status "Database restored successfully."
}

# Function to initialize database permissions and schema
initialize_database() {
    print_status "Initializing database permissions and schema..."

    export PGPASSWORD="$TARGET_DB_PASSWORD"

    # Create schema owner role if it doesn't exist
    psql -U "$TARGET_DB_USER" -h "$TARGET_DB_HOST" -p "$TARGET_DB_PORT" -d "$DB_NAME" -c "
        DO \$\$
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = '$SCHEMA_OWNER') THEN
                CREATE ROLE $SCHEMA_OWNER;
            END IF;
        END
        \$\$;
    " || {
        print_error "Failed to create schema owner role."
        exit 1
    }

    # Connect to the database first, then execute commands
    psql -U "$TARGET_DB_USER" -h "$TARGET_DB_HOST" -p "$TARGET_DB_PORT" -d "$DB_NAME" -c "
        ALTER SCHEMA public RENAME TO $SCHEMA_OWNER;
        ALTER DATABASE $DB_NAME SET search_path TO $SCHEMA_OWNER, public;
        GRANT CONNECT ON DATABASE $DB_NAME TO $SCHEMA_OWNER;
        REVOKE ALL ON DATABASE $DB_NAME FROM PUBLIC;
        REVOKE CREATE ON SCHEMA $SCHEMA_OWNER FROM PUBLIC;

        CREATE ROLE r_rw_$DB_NAME;
        GRANT CONNECT ON DATABASE $DB_NAME TO r_rw_$DB_NAME;
        GRANT USAGE ON SCHEMA $SCHEMA_OWNER TO r_rw_$DB_NAME;
        GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA $SCHEMA_OWNER TO r_rw_$DB_NAME;
        ALTER DEFAULT PRIVILEGES FOR ROLE $SCHEMA_OWNER GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO r_rw_$DB_NAME;
        GRANT USAGE ON ALL SEQUENCES IN SCHEMA $SCHEMA_OWNER TO r_rw_$DB_NAME;
        ALTER DEFAULT PRIVILEGES FOR ROLE $SCHEMA_OWNER GRANT USAGE, SELECT ON SEQUENCES TO r_rw_$DB_NAME;
        ALTER DEFAULT PRIVILEGES FOR ROLE $SCHEMA_OWNER GRANT EXECUTE ON FUNCTIONS TO r_rw_$DB_NAME;

        CREATE ROLE r_rc_$DB_NAME;
        GRANT CONNECT ON DATABASE $DB_NAME TO r_rc_$DB_NAME;
        GRANT USAGE, CREATE ON SCHEMA $SCHEMA_OWNER TO r_rc_$DB_NAME;
        GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA $SCHEMA_OWNER TO r_rc_$DB_NAME;
        GRANT USAGE ON ALL SEQUENCES IN SCHEMA $SCHEMA_OWNER TO r_rc_$DB_NAME;
        GRANT TEMPORARY ON DATABASE $DB_NAME TO r_rc_$DB_NAME;
        GRANT CREATE ON DATABASE $DB_NAME TO r_rc_$DB_NAME;

        GRANT r_rw_$DB_NAME TO $SCHEMA_OWNER;
        GRANT r_rc_$DB_NAME TO $SCHEMA_OWNER;
    " || {
        print_error "Failed to initialize database permissions."
        exit 1
    }

    print_status "Database permissions initialized successfully."
}

# Function to change table and sequence owners
change_owners() {
    print_status "Changing table and sequence owners..."

    export PGPASSWORD="$TARGET_DB_PASSWORD"

    # Generate and execute ALTER TABLE statements
    print_status "Updating table owners..."
    psql -U "$TARGET_DB_USER" -h "$TARGET_DB_HOST" -p "$TARGET_DB_PORT" -d "$DB_NAME" -t -c "
        SELECT 'ALTER TABLE ' || schemaname || '.' || tablename || ' OWNER TO $SCHEMA_OWNER;'
        FROM pg_tables
        WHERE schemaname = '$SCHEMA_OWNER';
    " | while read -r stmt; do
        if [[ -n "$stmt" ]]; then
            psql -U "$TARGET_DB_USER" -h "$TARGET_DB_HOST" -p "$TARGET_DB_PORT" -d "$DB_NAME" -c "$stmt"
        fi
    done

    # Generate and execute ALTER SEQUENCE statements
    print_status "Updating sequence owners..."
    psql -U "$TARGET_DB_USER" -h "$TARGET_DB_HOST" -p "$TARGET_DB_PORT" -d "$DB_NAME" -t -c "
        SELECT 'ALTER SEQUENCE ' || sequence_schema || '.' || sequence_name || ' OWNER TO $SCHEMA_OWNER;'
        FROM information_schema.sequences
        WHERE sequence_schema = '$SCHEMA_OWNER';
    " | while read -r stmt; do
        if [[ -n "$stmt" ]]; then
            psql -U "$TARGET_DB_USER" -h "$TARGET_DB_HOST" -p "$TARGET_DB_PORT" -d "$DB_NAME" -c "$stmt"
        fi
    done

    print_status "Table and sequence owners updated successfully."
}

# Function to display summary
display_summary() {
    print_status "Migration completed successfully!"
    echo
    echo "Migration Summary:"
    echo "  - Database: $DB_NAME"
    echo "  - Host: $DB_HOST"
    echo "  - Schema Owner: $SCHEMA_OWNER"
    echo "  - Dump File: $DUMP_FILE"
    echo "  - Remote Server: $REMOTE_SERVER"
    echo
    print_status "Database is ready for use!"
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --restore-only)
            RESTORE_ONLY=true
            shift
            ;;
        --help)
            show_usage
            exit 0
            ;;
        *)
            print_error "Unknown option: $1"
            show_usage
            exit 1
            ;;
    esac
done

# Main execution
main() {
    echo "Database Migration Script"
    echo "========================"
    echo

    # Validate inputs
    validate_inputs "$@"

    # Show migration details
    print_status "Migration Details:"
    echo "  - Source DB: $SOURCE_DB_HOST:$SOURCE_DB_PORT/$SOURCE_DB_NAME"
    echo "  - Target DB: $DB_HOST:$DB_PORT/$DB_NAME"
    echo "  - User: $DB_USER"
    echo "  - Schema Owner: $SCHEMA_OWNER"
    echo "  - Dump File: $DUMP_FILE"
    echo "  - Remote Server: $REMOTE_SERVER"
    echo "  - Remote Path: $REMOTE_PATH"
    echo

    # Confirm migration
    read -p "Do you want to proceed with the migration? (y/N): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        print_status "Migration cancelled."
        exit 0
    fi

    # Execute migration steps
    test_db_connection
    recreate_database
    transfer_dump_file
    restore_database
    initialize_database
    change_owners
    display_summary
}

# Run main function
main