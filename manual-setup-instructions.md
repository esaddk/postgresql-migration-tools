# Manual Database Setup Instructions

Since psql is not available on your local system, here are the steps to manually set up the dummy database on Node 1:

## Option 1: Connect to Vagrant Node and Run Setup

### Step 1: SSH into Node 1
```bash
vagrant ssh node1
```

### Step 2: Transfer the SQL file to the node
In your local terminal (not the SSH session):
```bash
# Copy the setup script to the node
scp dummy_database.sql vagrant@192.168.56.10:/tmp/
```

### Step 3: Run the setup on Node 1
Once you're SSH'd into Node 1:
```bash
# Navigate to temp directory
cd /tmp

# Run the setup script as postgres user
sudo -u postgres psql -d postgres -f dummy_database.sql
```

### Step 4: Verify the setup
```bash
# Connect to the new database
sudo -u postgres psql -d migration_test_db

# List tables
\dt app.*

# Check record counts
SELECT schemaname||'.'||tablename as table_name, n_live_tup as records
FROM pg_stat_user_tables
ORDER BY n_live_tup DESC;

# List views
\dv

# List functions
\df

# Exit psql
\q
```

## Option 2: Use Vagrant File Sharing

If you have file sharing set up with Vagrant, the `dummy_database.sql` file might already be available on the node. Check:

```bash
# Once SSH'd into Node 1
ls /vagrant/  # Look for dummy_database.sql
sudo -u postgres psql -d postgres -f /vagrant/dummy_database.sql
```

## Option 3: Create the Database Manually in Smaller Steps

If the large SQL file causes issues, you can run the setup in smaller chunks:

### Create Database First
```bash
# SSH into Node 1
vagrant ssh node1

# Create database
sudo -u postgres createdb migration_test_db

# Connect to the database
sudo -u postgres psql -d migration_test_db
```

### Create Schemas and Basic Tables
```sql
-- Create schemas
CREATE SCHEMA app;
CREATE SCHEMA analytics;
CREATE SCHEMA reporting;
CREATE SCHEMA archival;

-- Create users table
CREATE TABLE app.users (
    id SERIAL PRIMARY KEY,
    username VARCHAR(50) UNIQUE NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    first_name VARCHAR(100),
    last_name VARCHAR(100),
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Create a few test records
INSERT INTO app.users (username, email, first_name, last_name, is_active) VALUES
('john_doe', 'john.doe@example.com', 'John', 'Doe', true),
('jane_smith', 'jane.smith@example.com', 'Jane', 'Smith', true),
('bob_wilson', 'bob.wilson@example.com', 'Bob', 'Wilson', false);
```

### Create Products Table
```sql
CREATE TABLE app.products (
    id SERIAL PRIMARY KEY,
    sku VARCHAR(100) UNIQUE NOT NULL,
    name VARCHAR(255) NOT NULL,
    price DECIMAL(10,2) NOT NULL,
    stock_quantity INTEGER DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO app.products (sku, name, price, stock_quantity) VALUES
('LAPTOP001', 'MacBook Pro 14"', 1999.99, 25),
('PHONE001', 'iPhone 15 Pro', 999.99, 50);
```

### Create Orders Table
```sql
CREATE TABLE app.orders (
    id SERIAL PRIMARY KEY,
    order_number VARCHAR(50) UNIQUE NOT NULL,
    user_id INTEGER REFERENCES app.users(id),
    total_amount DECIMAL(10,2) NOT NULL,
    status VARCHAR(20) DEFAULT 'pending',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO app.orders (order_number, user_id, total_amount, status) VALUES
('ORD-2024-001', 1, 1999.99, 'completed'),
('ORD-2024-002', 2, 999.99, 'shipped');
```

## After Setup is Complete

Once the database is set up, you can proceed with the migration test:

### Create Dump File (from Node 1)
```bash
# SSH into Node 1
vagrant ssh node1

# Create the dump
sudo -u postgres pg_dump -d migration_test_db | gzip > /tmp/migration_test_dump.sql.gz

# Copy dump to your local machine
# Exit SSH first, then run:
scp vagrant@192.168.56.10:/tmp/migration_test_dump.sql.gz ./
```

### Run Migration Test
```bash
# Back in your local terminal
./test-migration-between-nodes.sh --skip-creation
```

## Troubleshooting

### If you can't connect to Node 1:
```bash
# Check Vagrant status
vagrant status

# Restart the node if needed
vagrant reload node1
```

### If PostgreSQL isn't running on Node 1:
```bash
# SSH into Node 1
vagrant ssh node1

# Check PostgreSQL status
sudo systemctl status postgresql

# Start PostgreSQL if needed
sudo systemctl start postgresql
```

### If you get permission errors:
```bash
# Make sure postgres user has the right permissions
sudo -u postgres psql -d postgres
ALTER USER postgres WITH SUPERUSER;
\q
```

## Quick Verification

Once set up, you should have:
- Database: `migration_test_db`
- Tables in `app` schema
- At least `users`, `products`, and `orders` tables
- Some test data in each table

You can verify with:
```sql
SELECT schemaname, tablename, n_live_tup as records
FROM pg_stat_user_tables
ORDER BY n_live_tup DESC;
```