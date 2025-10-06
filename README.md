# Database Migration Tools

A comprehensive set of tools for PostgreSQL database migration, testing, and restore operations. This toolkit provides automated scripts for creating test databases, generating dumps, and performing database migrations between different PostgreSQL instances.

## 📁 Files Overview

| File | Description |
|------|-------------|
| `migrate_database.sh` | Main migration script with dump creation, transfer, and restore capabilities |
| `setup-dummy-database.sh` | Creates a comprehensive test database with realistic data |
| `dummy_database.sql` | SQL schema for creating migration test database |
| `.env.example` | Configuration template file |
| `.env` | Your active configuration (copy from .env.example) |

## 🚀 Quick Start

### 1. Setup Configuration

```bash
# Copy the configuration template
cp .env.example .env

# Edit your database settings
nano .env
```

### 2. Basic Usage

```bash
# Full migration (create dump + transfer + restore)
./migrate_database.sh

# Restore-only mode (use existing dump file)
./migrate_database.sh --restore-only

# Show help and options
./migrate_database.sh --help
```

## ⚙️ Configuration (.env)

All database settings are configured through the `.env` file:

```bash
# Source Database Configuration (for dump creation)
SOURCE_DB_HOST=192.168.56.10
SOURCE_DB_PORT=5432
SOURCE_DB_NAME=migration_test_db
SOURCE_DB_USER=postgres
SOURCE_DB_PASSWORD=postgres

# Target Database Configuration (for restore)
TARGET_DB_HOST=192.168.56.11
TARGET_DB_PORT=5432
TARGET_DB_NAME=migration_test_db
TARGET_DB_USER=postgres
TARGET_DB_PASSWORD=postgres

# Migration Configuration
SCHEMA_OWNER=app_user_owner
REMOTE_SERVER=root@192.168.56.11
REMOTE_PATH=/var/lib/postgresql/dmp
DUMP_FILE=migration_test_db.sql
SKIP_TRANSFER=false
```

### Configuration Options

| Variable | Description | Example |
|----------|-------------|---------|
| `SOURCE_DB_HOST` | Source database hostname | `192.168.56.10` |
| `SOURCE_DB_PORT` | Source database port | `5432` |
| `SOURCE_DB_NAME` | Source database name | `migration_test_db` |
| `TARGET_DB_HOST` | Target database hostname | `192.168.56.11` |
| `TARGET_DB_PORT` | Target database port | `5433` |
| `TARGET_DB_NAME` | Target database name | `migration_test_db` |
| `SCHEMA_OWNER` | Owner schema name | `app_user_owner` |
| `REMOTE_SERVER` | SSH server for file transfer | `root@192.168.56.11` |
| `REMOTE_PATH` | Remote dump file path | `/var/lib/postgresql/dmp` |
| `DUMP_FILE` | Dump file name | `migration_test_db_20251006.sql` |
| `SKIP_TRANSFER` | Skip file transfer if true | `false` |

## 📋 Features

### 🔄 Migration Modes

#### 1. Full Migration Mode
```bash
./migrate_database.sh
```
- Creates dump from source database
- Transfers dump file to remote server (if needed)
- Restores database to target instance
- Sets up proper permissions and roles
- Updates table and sequence owners

#### 2. Restore-Only Mode
```bash
./migrate_database.sh --restore-only
```
- Uses existing dump file (specified in `DUMP_FILE` in `.env`)
- Restores database directly from local machine
- Sets up permissions and roles
- **No SSH keys required** for database operations

### 📁 File Management

#### Smart Transfer Detection
- Automatically checks if dump file exists on remote server
- Compares file sizes to ensure integrity
- Skips transfer if file already exists and matches
- Transfers only when necessary

#### Skip Transfer Option
```bash
# In .env
SKIP_TRANSFER=true
```
- Completely bypasses file transfer
- Assumes dump file already exists on remote server
- Useful for manual file management scenarios

### 🛡️ Database Operations

#### Database Recreation
- Automatically drops existing database if present
- Creates fresh database with specified name
- Ensures clean restore environment

#### Permission Management
- Creates schema owner role if needed
- Sets up read/write and read-only roles
- Configures proper schema permissions
- Sets database search path

#### Object Ownership
- Updates table owners to schema owner
- Updates sequence owners to schema owner
- Maintains proper object hierarchy

## 🎯 Use Cases

### 1. Development Testing
```bash
# Create test database and migrate
./setup-dummy-database.sh
./migrate_database.sh --restore-only
```

### 2. Production Migration
```bash
# Configure production settings in .env
# Then run full migration
./migrate_database.sh
```

### 3. Disaster Recovery
```bash
# Use existing backup file
./migrate_database.sh --restore-only
```

### 4. Multiple Environments
```bash
# Have multiple .env files for different environments
cp .env .env.staging
cp .env .env.production

# Use specific environment
ln -sf .env.staging .env
./migrate_database.sh --restore-only
```

## 🔧 Advanced Usage

### Manual Dump File Selection
```bash
# Override DUMP_FILE from .env
./migrate_database.sh --restore-only
# (Uses DUMP_FILE from .env)
```

### SSH Key Setup (Optional)
For full migration mode with file transfer, you may need SSH keys:

```bash
# Generate SSH key
ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa -N ""

# Copy to remote servers
ssh-copy-id postgres@SOURCE_DB_HOST
ssh-copy-id root@TARGET_DB_HOST
```

### Direct Database Operations
The restore-only mode works without SSH keys by connecting directly to the target database:

```bash
# This works completely locally - no SSH required!
./migrate_database.sh --restore-only
```

## 📊 Database Schema

The test database includes:

- **4 Schemas**: `app`, `analytics`, `reporting`, `archival`
- **11 Tables**: users, products, orders, reviews, categories, analytics tables
- **3 Views**: customer_summary, product_performance, sales_analytics
- **7 Functions**: business logic functions for orders, recommendations, analytics
- **Sample Data**: Realistic test data with relationships
- **Indexes & Triggers**: Performance optimizations and data integrity

## 🛠️ Troubleshooting

### Common Issues

#### 1. "Database connection failed"
```bash
# Check .env configuration
# Verify target database is running
# Test connection manually:
psql -h $TARGET_DB_HOST -p $TARGET_DB_PORT -U $TARGET_DB_USER -d $TARGET_DB_NAME
```

#### 2. "Dump file not found"
```bash
# Check DUMP_FILE in .env
# Verify file exists locally:
ls -la $DUMP_FILE
```

#### 3. "Permission denied" during file transfer
```bash
# SSH keys needed for transfer mode
# Or use restore-only mode (no SSH required):
./migrate_database.sh --restore-only
```

#### 4. "Role does not exist" error
- Script automatically creates roles as needed
- This error should not occur with latest version

### Debug Mode

For debugging, you can manually run individual steps:

```bash
# Test database connection
export PGPASSWORD=$TARGET_DB_PASSWORD
psql -h $TARGET_DB_HOST -p $TARGET_DB_PORT -U $TARGET_DB_USER -c "SELECT 1;"

# Test restore manually
psql -h $TARGET_DB_HOST -p $TARGET_DB_PORT -U $TARGET_DB_USER -d $TARGET_DB_NAME < $DUMP_FILE
```

## 📝 Examples

### Example 1: Local Development Setup
```bash
# 1. Setup test database
./setup-dummy-database.sh

# 2. Configure .env for local testing
TARGET_DB_HOST=localhost
TARGET_DB_PORT=5432
DUMP_FILE=migration_test_db_20251006_095438.sql

# 3. Test restore
./migrate_database.sh --restore-only
```

### Example 2: Production Migration
```bash
# 1. Configure production settings in .env
SOURCE_DB_HOST=prod-db.company.com
TARGET_DB_HOST=dr-db.company.com
SOURCE_DB_PASSWORD=prod_password
TARGET_DB_PASSWORD=dr_password

# 2. Run full migration
./migrate_database.sh
```

### Example 3: Skip Transfer Mode
```bash
# 1. In .env
SKIP_TRANSFER=true
DUMP_FILE=backup.sql

# 2. Manually copy dump file to remote server
scp backup.sql $REMOTE_SERVER:$REMOTE_PATH/

# 3. Run migration (will skip transfer)
./migrate_database.sh --restore-only
```

## 🔒 Security Considerations

- Database passwords are stored in `.env` file - protect this file
- SSH keys provide secure file transfer without password exposure
- Script validates database connections before operations
- Roles and permissions follow principle of least privilege

## 🤝 Contributing

1. Update `.env.example` with new configuration options
2. Update this README with new features
3. Test both migration modes thoroughly
4. Ensure backward compatibility

## 📄 License

This tool is provided as-is for database migration operations. Use at your own risk and always backup your data before migrations.