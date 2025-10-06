#!/bin/bash

# Dummy Database Setup Script for Node 1
# Creates a comprehensive test database on 192.168.56.10:5432

set -e

# Database configuration
DB_HOST="192.168.56.10"
DB_PORT="5432"
DB_USER="postgres"
DB_PASSWORD="postgres"
DB_NAME="migration_test_db"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

print_status() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_header() {
    echo -e "${BLUE}=== $1 ===${NC}"
}

# Test database connectivity
test_connectivity() {
    print_header "TESTING DATABASE CONNECTIVITY"

    # Test basic network connectivity
    if ping -c 1 $DB_HOST > /dev/null 2>&1; then
        print_status "✓ Network connectivity to $DB_HOST"
    else
        print_error "✗ Network connectivity to $DB_HOST failed"
        exit 1
    fi

    # Test PostgreSQL port
    if timeout 5 bash -c "</dev/tcp/$DB_HOST/$DB_PORT" 2>/dev/null; then
        print_status "✓ PostgreSQL port $DB_PORT is open"
    else
        print_error "✗ PostgreSQL port $DB_PORT is not accessible"
        exit 1
    fi

    # Test PostgreSQL connection (try basic connection)
    print_status "Testing PostgreSQL connection..."
    if command -v psql > /dev/null 2>&1; then
        if PGPASSWORD=$DB_PASSWORD psql -h $DB_HOST -p $DB_PORT -U $DB_USER -d postgres -c "SELECT 1;" > /dev/null 2>&1; then
            print_status "✓ PostgreSQL connection successful"
            USE_PSL=true
        else
            print_error "✗ PostgreSQL connection with psql failed"
            exit 1
        fi
    else
        print_error "✗ psql not available"
        exit 1
    fi
}

# Create comprehensive SQL script for dummy database
create_dummy_database_sql() {
    print_header "CREATING DUMMY DATABASE SQL"

    cat > dummy_database.sql << 'EOF'
-- Dummy Database for Migration Testing
-- This script creates a comprehensive test database with various PostgreSQL objects

-- Drop and recreate database
DROP DATABASE IF EXISTS migration_test_db;
CREATE DATABASE migration_test_db;

-- Connect to the new database
\c migration_test_db;

-- Create schemas for organization
CREATE SCHEMA app;
CREATE SCHEMA analytics;
CREATE SCHEMA reporting;
CREATE SCHEMA archival;

-- Create users table (primary data)
CREATE TABLE app.users (
    id SERIAL PRIMARY KEY,
    username VARCHAR(50) UNIQUE NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    first_name VARCHAR(100),
    last_name VARCHAR(100),
    phone VARCHAR(20),
    date_of_birth DATE,
    is_active BOOLEAN DEFAULT true,
    email_verified BOOLEAN DEFAULT false,
    last_login TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Create user_profiles table (extended user data)
CREATE TABLE app.user_profiles (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES app.users(id) ON DELETE CASCADE,
    bio TEXT,
    avatar_url VARCHAR(500),
    preferences JSONB DEFAULT '{}',
    settings JSONB DEFAULT '{}',
    address JSONB,
    social_links JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Create categories table (hierarchical)
CREATE TABLE app.categories (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    slug VARCHAR(100) UNIQUE NOT NULL,
    description TEXT,
    parent_id INTEGER REFERENCES app.categories(id),
    sort_order INTEGER DEFAULT 0,
    is_active BOOLEAN DEFAULT true,
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Create products table (main entities)
CREATE TABLE app.products (
    id SERIAL PRIMARY KEY,
    sku VARCHAR(100) UNIQUE NOT NULL,
    name VARCHAR(255) NOT NULL,
    slug VARCHAR(255) UNIQUE NOT NULL,
    description TEXT,
    short_description TEXT,
    category_id INTEGER REFERENCES app.categories(id),
    price DECIMAL(10,2) NOT NULL,
    compare_price DECIMAL(10,2),
    cost_price DECIMAL(10,2),
    weight DECIMAL(8,3),
    dimensions JSONB,
    images JSONB DEFAULT '[]',
    tags TEXT[],
    metadata JSONB DEFAULT '{}',
    stock_quantity INTEGER DEFAULT 0,
    track_inventory BOOLEAN DEFAULT true,
    allow_backorder BOOLEAN DEFAULT false,
    is_active BOOLEAN DEFAULT true,
    featured BOOLEAN DEFAULT false,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Create orders table (transactional data)
CREATE TABLE app.orders (
    id SERIAL PRIMARY KEY,
    order_number VARCHAR(50) UNIQUE NOT NULL,
    user_id INTEGER REFERENCES app.users(id),
    status VARCHAR(20) NOT NULL DEFAULT 'pending',
    currency VARCHAR(3) DEFAULT 'USD',
    subtotal DECIMAL(10,2) NOT NULL,
    tax_amount DECIMAL(10,2) DEFAULT 0,
    shipping_amount DECIMAL(10,2) DEFAULT 0,
    discount_amount DECIMAL(10,2) DEFAULT 0,
    total_amount DECIMAL(10,2) NOT NULL,
    shipping_address JSONB,
    billing_address JSONB,
    notes TEXT,
    payment_status VARCHAR(20) DEFAULT 'pending',
    payment_method VARCHAR(50),
    transaction_id VARCHAR(255),
    shipped_at TIMESTAMP WITH TIME ZONE,
    delivered_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Create order_items table (order details)
CREATE TABLE app.order_items (
    id SERIAL PRIMARY KEY,
    order_id INTEGER REFERENCES app.orders(id) ON DELETE CASCADE,
    product_id INTEGER REFERENCES app.products(id),
    quantity INTEGER NOT NULL,
    unit_price DECIMAL(10,2) NOT NULL,
    total_price DECIMAL(10,2) NOT NULL,
    product_snapshot JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Create reviews table (user-generated content)
CREATE TABLE app.reviews (
    id SERIAL PRIMARY KEY,
    product_id INTEGER REFERENCES app.products(id),
    user_id INTEGER REFERENCES app.users(id),
    rating INTEGER CHECK (rating >= 1 AND rating <= 5),
    title VARCHAR(255),
    content TEXT,
    is_verified BOOLEAN DEFAULT false,
    is_approved BOOLEAN DEFAULT true,
    helpful_count INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Create analytics tables
CREATE TABLE analytics.page_views (
    id BIGSERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES app.users(id),
    session_id VARCHAR(255),
    url VARCHAR(1000),
    referrer VARCHAR(1000),
    user_agent TEXT,
    ip_address INET,
    country_code VARCHAR(2),
    duration_seconds INTEGER,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE analytics.events (
    id BIGSERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES app.users(id),
    event_type VARCHAR(50) NOT NULL,
    event_data JSONB,
    session_id VARCHAR(255),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Create reporting tables
CREATE TABLE reporting.daily_metrics (
    id SERIAL PRIMARY KEY,
    metric_date DATE UNIQUE NOT NULL,
    total_users INTEGER DEFAULT 0,
    active_users INTEGER DEFAULT 0,
    new_users INTEGER DEFAULT 0,
    total_orders INTEGER DEFAULT 0,
    total_revenue DECIMAL(10,2) DEFAULT 0,
    total_products INTEGER DEFAULT 0,
    page_views INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Create archival tables
CREATE TABLE archival.user_activity_log (
    id BIGSERIAL PRIMARY KEY,
    user_id INTEGER,
    action VARCHAR(100),
    details JSONB,
    ip_address INET,
    user_agent TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Create indexes for performance
CREATE INDEX idx_users_email ON app.users(email);
CREATE INDEX idx_users_username ON app.users(username);
CREATE INDEX idx_users_is_active ON app.users(is_active);
CREATE INDEX idx_users_created_at ON app.users(created_at);

CREATE INDEX idx_user_profiles_user_id ON app.user_profiles(user_id);

CREATE INDEX idx_categories_parent_id ON app.categories(parent_id);
CREATE INDEX idx_categories_slug ON app.categories(slug);
CREATE INDEX idx_categories_is_active ON app.categories(is_active);

CREATE INDEX idx_products_category_id ON app.products(category_id);
CREATE INDEX idx_products_sku ON app.products(sku);
CREATE INDEX idx_products_slug ON app.products(slug);
CREATE INDEX idx_products_is_active ON app.products(is_active);
CREATE INDEX idx_products_featured ON app.products(featured);
CREATE INDEX idx_products_price ON app.products(price);
CREATE INDEX idx_products_created_at ON app.products(created_at);
CREATE INDEX idx_products_tags ON app.products USING GIN(tags);

CREATE INDEX idx_orders_user_id ON app.orders(user_id);
CREATE INDEX idx_orders_status ON app.orders(status);
CREATE INDEX idx_orders_created_at ON app.orders(created_at);
CREATE INDEX idx_orders_total_amount ON app.orders(total_amount);
CREATE INDEX idx_orders_order_number ON app.orders(order_number);

CREATE INDEX idx_order_items_order_id ON app.order_items(order_id);
CREATE INDEX idx_order_items_product_id ON app.order_items(product_id);

CREATE INDEX idx_reviews_product_id ON app.reviews(product_id);
CREATE INDEX idx_reviews_user_id ON app.reviews(user_id);
CREATE INDEX idx_reviews_rating ON app.reviews(rating);
CREATE INDEX idx_reviews_created_at ON app.reviews(created_at);

CREATE INDEX idx_page_views_user_id ON analytics.page_views(user_id);
CREATE INDEX idx_page_views_created_at ON analytics.page_views(created_at);
CREATE INDEX idx_page_views_url ON analytics.page_views(url);
CREATE INDEX idx_page_views_session_id ON analytics.page_views(session_id);

CREATE INDEX idx_events_user_id ON analytics.events(user_id);
CREATE INDEX idx_events_event_type ON analytics.events(event_type);
CREATE INDEX idx_events_created_at ON analytics.events(created_at);

CREATE INDEX idx_daily_metrics_metric_date ON reporting.daily_metrics(metric_date);

CREATE INDEX idx_user_activity_log_user_id ON archival.user_activity_log(user_id);
CREATE INDEX idx_user_activity_log_created_at ON archival.user_activity_log(created_at);

-- Create updated_at trigger function
CREATE OR REPLACE FUNCTION app.update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Create triggers for updated_at
CREATE TRIGGER update_users_updated_at BEFORE UPDATE ON app.users
    FOR EACH ROW EXECUTE FUNCTION app.update_updated_at_column();

CREATE TRIGGER update_user_profiles_updated_at BEFORE UPDATE ON app.user_profiles
    FOR EACH ROW EXECUTE FUNCTION app.update_updated_at_column();

CREATE TRIGGER update_categories_updated_at BEFORE UPDATE ON app.categories
    FOR EACH ROW EXECUTE FUNCTION app.update_updated_at_column();

CREATE TRIGGER update_products_updated_at BEFORE UPDATE ON app.products
    FOR EACH ROW EXECUTE FUNCTION app.update_updated_at_column();

CREATE TRIGGER update_orders_updated_at BEFORE UPDATE ON app.orders
    FOR EACH ROW EXECUTE FUNCTION app.update_updated_at_column();

CREATE TRIGGER update_reviews_updated_at BEFORE UPDATE ON app.reviews
    FOR EACH ROW EXECUTE FUNCTION app.update_updated_at_column();

-- Insert comprehensive test data
-- Categories (hierarchical)
INSERT INTO app.categories (name, slug, description, sort_order) VALUES
('Electronics', 'electronics', 'Electronic devices and accessories', 1),
('Computers', 'computers', 'Laptops, desktops, and computer accessories', 2),
('Smartphones', 'smartphones', 'Mobile phones and accessories', 3),
('Tablets', 'tablets', 'Tablet computers and accessories', 4),
('Clothing', 'clothing', 'Fashion and apparel', 5),
("Men's Clothing", 'mens-clothing', "Men's fashion and apparel", 6),
("Women's Clothing", 'womens-clothing', "Women's fashion and apparel", 7),
('Books', 'books', 'Books and educational materials', 8),
('Fiction', 'fiction', 'Fiction books and novels', 9),
('Non-Fiction', 'non-fiction', 'Non-fiction books and educational materials', 10),
('Home & Garden', 'home-garden', 'Home improvement and garden supplies', 11),
('Furniture', 'furniture', 'Furniture and home decor', 12),
('Garden Tools', 'garden-tools', 'Gardening tools and supplies', 13);

-- Update parent categories
UPDATE app.categories SET parent_id = (SELECT id FROM app.categories WHERE slug = 'electronics') WHERE slug IN ('computers', 'smartphones', 'tablets');
UPDATE app.categories SET parent_id = (SELECT id FROM app.categories WHERE slug = 'clothing') WHERE slug IN ('mens-clothing', 'womens-clothing');
UPDATE app.categories SET parent_id = (SELECT id FROM app.categories WHERE slug = 'books') WHERE slug IN ('fiction', 'non-fiction');
UPDATE app.categories SET parent_id = (SELECT id FROM app.categories WHERE slug = 'home-garden') WHERE slug IN ('furniture', 'garden-tools');

-- Users
INSERT INTO app.users (username, email, password_hash, first_name, last_name, phone, date_of_birth, is_active, email_verified) VALUES
('john_doe', 'john.doe@example.com', '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewdBPj/RK.s5uO.G', 'John', 'Doe', '+1234567890', '1985-05-15', true, true),
('jane_smith', 'jane.smith@example.com', '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewdBPj/RK.s5uO.G', 'Jane', 'Smith', '+1234567891', '1990-08-22', true, true),
('bob_wilson', 'bob.wilson@example.com', '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewdBPj/RK.s5uO.G', 'Bob', 'Wilson', '+1234567892', '1982-12-03', false, true),
('alice_brown', 'alice.brown@example.com', '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewdBPj/RK.s5uO.G', 'Alice', 'Brown', '+1234567893', '1995-03-17', true, false),
('charlie_davis', 'charlie.davis@example.com', '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewdBPj/RK.s5uO.G', 'Charlie', 'Davis', '+1234567894', '1988-07-09', true, true),
('emma_jones', 'emma.jones@example.com', '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewdBPj/RK.s5uO.G', 'Emma', 'Jones', '+1234567895', '1992-11-25', true, false),
('frank_miller', 'frank.miller@example.com', '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewdBPj/RK.s5uO.G', 'Frank', 'Miller', '+1234567896', '1980-01-30', true, true),
('grace_taylor', 'grace.taylor@example.com', '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewdBPj/RK.s5uO.G', 'Grace', 'Taylor', '+1234567897', '1993-06-12', false, false),
('henry_clark', 'henry.clark@example.com', '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewdBPj/RK.s5uO.G', 'Henry', 'Clark', '+1234567898', '1987-09-04', true, true),
('ivy_white', 'ivy.white@example.com', '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewdBPj/RK.s5uO.G', 'Ivy', 'White', '+1234567899', '1991-04-21', true, true);

-- User profiles
INSERT INTO app.user_profiles (user_id, bio, preferences, settings, address) VALUES
(1, 'Software engineer passionate about technology and innovation.', '{"theme": "dark", "language": "en", "notifications": true}', '{"privacy": "public", "newsletter": true}', '{"street": "123 Tech St", "city": "San Francisco", "state": "CA", "zip": "94102"}'),
(2, 'Digital marketing specialist with a love for creative campaigns.', '{"theme": "light", "language": "en", "notifications": false}', '{"privacy": "friends", "newsletter": false}', '{"street": "456 Market St", "city": "New York", "state": "NY", "zip": "10001"}'),
(3, 'Fitness enthusiast and personal trainer.', '{"theme": "light", "language": "en", "notifications": true}', '{"privacy": "public", "newsletter": true}', '{"street": "789 Fitness Ave", "city": "Los Angeles", "state": "CA", "zip": "90210"}'),
(4, 'Travel blogger exploring the world one destination at a time.', '{"theme": "dark", "language": "en", "notifications": true}', '{"privacy": "public", "newsletter": true}', '{"street": "321 Travel Rd", "city": "Chicago", "state": "IL", "zip": "60601"}'),
(5, 'Food lover and amateur chef experimenting with international cuisines.', '{"theme": "light", "language": "en", "notifications": false}', '{"privacy": "friends", "newsletter": false}', '{"street": "654 Food Lane", "city": "Houston", "state": "TX", "zip": "77001"}');

-- Products
INSERT INTO app.products (sku, name, slug, description, category_id, price, compare_price, cost_price, weight, stock_quantity, tags, featured) VALUES
('LAPTOP001', 'MacBook Pro 14"', 'macbook-pro-14', 'Latest MacBook Pro with M2 chip, 16GB RAM, 512GB SSD. Perfect for professionals and creatives.', 2, 1999.99, 2199.99, 1500.00, 1.6, 25, ARRAY['apple', 'laptop', 'premium', 'm2'], true),
('LAPTOP002', 'Dell XPS 13', 'dell-xps-13', 'Ultra-thin laptop with Intel Core i7, 16GB RAM, 512GB SSD. Great for portability and performance.', 2, 1299.99, 1499.99, 900.00, 1.2, 15, ARRAY['dell', 'laptop', 'ultrabook', 'intel'], false),
('LAPTOP003', 'ThinkPad X1 Carbon', 'thinkpad-x1-carbon', 'Business laptop with Intel Core i5, 8GB RAM, 256GB SSD. Durable and reliable.', 2, 1499.99, 1699.99, 1100.00, 1.1, 20, ARRAY['lenovo', 'laptop', 'business'], false),
('PHONE001', 'iPhone 15 Pro', 'iphone-15-pro', 'Latest iPhone with A17 Pro chip, titanium design, ProRAW photography. Flagship experience.', 3, 999.99, 1099.99, 750.00, 0.2, 50, ARRAY['apple', 'smartphone', 'premium', 'a17-pro'], true),
('PHONE002', 'Samsung Galaxy S24', 'samsung-galaxy-s24', 'Flagship Android with Snapdragon 8 Gen 3, AI features, excellent camera.', 3, 899.99, 999.99, 600.00, 0.18, 30, ARRAY['samsung', 'android', 'smartphone', 'ai'], true),
('PHONE003', 'Google Pixel 8', 'google-pixel-8', 'Pure Android experience with Tensor G3 chip, amazing camera, clean interface.', 3, 699.99, 799.99, 450.00, 0.19, 40, ARRAY['google', 'android', 'smartphone', 'camera'], false),
('TABLET001', 'iPad Pro 12.9"', 'ipad-pro-12-9', 'Professional tablet with M2 chip, Liquid Retina XDR display, Apple Pencil support.', 4, 1099.99, 1199.99, 800.00, 0.68, 20, ARRAY['apple', 'tablet', 'premium', 'm2'], true),
('TABLET002', 'Samsung Galaxy Tab S9', 'samsung-galaxy-tab-s9', 'Android tablet with Snapdragon 8 Gen 2, AMOLED display, S Pen included.', 4, 799.99, 899.99, 550.00, 0.5, 25, ARRAY['samsung', 'android', 'tablet', 's-pen'], false),
('BOOK001', 'PostgreSQL 15 Handbook', 'postgresql-15-handbook', 'Comprehensive guide to PostgreSQL 15, covering administration, development, and optimization.', 9, 49.99, 59.99, 12.00, 0.8, 200, ARRAY['database', 'postgresql', 'programming', 'reference'], false),
('BOOK002', 'Docker Deep Dive', 'docker-deep-dive', 'Complete guide to Docker containerization, from basics to advanced topics.', 9, 39.99, 49.99, 8.00, 0.6, 150, ARRAY['docker', 'containers', 'devops', 'programming'], false),
('CHAIR001', 'Ergonomic Office Chair', 'ergonomic-office-chair', 'Comfortable office chair with lumbar support, adjustable height, breathable mesh back.', 12, 299.99, 349.99, 180.00, 15.2, 10, ARRAY['furniture', 'office', 'ergonomic'], false),
('DESK001', 'Standing Desk Converter', 'standing-desk-converter', 'Adjustable desk converter for sitting/standing workstation, spacious surface.', 12, 199.99, 249.99, 120.00, 12.5, 15, ARRAY['furniture', 'office', 'ergonomic'], false);

-- Orders
INSERT INTO app.orders (order_number, user_id, status, subtotal, tax_amount, shipping_amount, discount_amount, total_amount, shipping_address, payment_status, payment_method) VALUES
('ORD-2024-001', 1, 'completed', 1999.99, 160.00, 0.00, 0.00, 2159.99, '{"street": "123 Tech St", "city": "San Francisco", "state": "CA", "zip": "94102"}', 'paid', 'credit_card'),
('ORD-2024-002', 2, 'shipped', 1799.98, 144.00, 15.00, 0.00, 1958.98, '{"street": "456 Market St", "city": "New York", "state": "NY", "zip": "10001"}', 'paid', 'paypal'),
('ORD-2024-003', 3, 'pending', 109.98, 8.80, 5.00, 0.00, 123.78, '{"street": "789 Fitness Ave", "city": "Los Angeles", "state": "CA", "zip": "90210"}', 'pending', 'credit_card'),
('ORD-2024-004', 1, 'delivered', 1899.98, 152.00, 0.00, 100.00, 2051.98, '{"street": "123 Tech St", "city": "San Francisco", "state": "CA", "zip": "94102"}', 'paid', 'credit_card'),
('ORD-2024-005', 4, 'processing', 79.99, 6.40, 8.00, 0.00, 94.39, '{"street": "321 Travel Rd", "city": "Chicago", "state": "IL", "zip": "60601"}', 'paid', 'debit_card'),
('ORD-2024-006', 5, 'cancelled', 1299.99, 104.00, 0.00, 0.00, 1403.99, '{"street": "654 Food Lane", "city": "Houston", "state": "TX", "zip": "77001"}', 'refunded', 'credit_card'),
('ORD-2024-007', 2, 'completed', 999.99, 80.00, 0.00, 0.00, 1079.99, '{"street": "456 Market St", "city": "New York", "state": "NY", "zip": "10001"}', 'paid', 'paypal'),
('ORD-2024-008', 6, 'shipped', 49.99, 4.00, 5.00, 0.00, 58.99, '{"street": "987 Business Ave", "city": "Boston", "state": "MA", "zip": "02101"}', 'paid', 'credit_card'),
('ORD-2024-009', 7, 'completed', 1099.99, 88.00, 0.00, 50.00, 1137.99, '{"street": "246 Corporate Dr", "city": "Seattle", "state": "WA", "zip": "98101"}', 'paid', 'credit_card'),
('ORD-2024-010', 8, 'delivered', 299.99, 24.00, 12.00, 0.00, 335.99, '{"street": "135 Home St", "city": "Portland", "state": "OR", "zip": "97201"}', 'paid', 'debit_card');

-- Order items
INSERT INTO app.order_items (order_id, product_id, quantity, unit_price, total_price) VALUES
(1, 1, 1, 1999.99, 1999.99),
(2, 1, 1, 1999.99, 1999.99),
(2, 2, -1, 200.00, -200.00),  -- Discount applied
(3, 5, 1, 89.99, 89.99),
(3, 10, 1, 19.99, 19.99),
(4, 1, 1, 1999.99, 1999.99),
(4, 5, -1, 100.00, -100.00),  -- Discount applied
(5, 8, 1, 79.99, 79.99),
(7, 5, 1, 999.99, 999.99),
(8, 10, 1, 49.99, 49.99),
(8, 11, 1, 9.00, 9.00),
(9, 8, 1, 1099.99, 1099.99),
(10, 12, 1, 299.99, 299.99);

-- Reviews
INSERT INTO app.reviews (product_id, user_id, rating, title, content, is_verified, is_approved) VALUES
(1, 1, 5, 'Amazing laptop!', 'The MacBook Pro exceeded my expectations. The M2 chip is incredibly fast and the battery life is outstanding.', true, true),
(1, 2, 4, 'Great but expensive', 'Excellent performance and build quality, but the price is quite high. Still worth it for professionals.', true, true),
(5, 3, 5, 'Best iPhone yet!', 'The camera improvements are remarkable. The titanium design feels premium and the A17 Pro is blazing fast.', true, true),
(5, 4, 4, 'Love it but...', 'Great phone overall. My only complaint is the battery life could be better with heavy use.', true, true),
(10, 5, 5, 'Perfect PostgreSQL guide', 'Comprehensive and well-written. Helped me understand advanced PostgreSQL concepts.', true, true),
(11, 1, 4, 'Very comfortable', 'Great chair for long work sessions. My back feels much better after using this for a month.', true, true);

-- Analytics data
INSERT INTO analytics.page_views (user_id, session_id, url, referrer, user_agent, ip_address, country_code, duration_seconds) VALUES
(1, 'sess_001', '/products/macbook-pro-14', 'https://google.com', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)', '192.168.1.100', 'US', 180),
(1, 'sess_001', '/cart', 'https://example.com/products/macbook-pro-14', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)', '192.168.1.100', 'US', 45),
(2, 'sess_002', '/products/iphone-15-pro', 'https://facebook.com', 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)', '192.168.1.101', 'CA', 120),
(3, 'sess_003', '/', 'https://google.com', 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0)', '192.168.1.102', 'US', 60),
(1, 'sess_004', '/orders', 'https://example.com/dashboard', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)', '192.168.1.100', 'US', 90),
(4, 'sess_005', '/products/ergonomic-office-chair', 'https://duckduckgo.com', 'Mozilla/5.0 (X11; Linux x86_64)', '192.168.1.103', 'US', 150);

INSERT INTO analytics.events (user_id, event_type, event_data, session_id) VALUES
(1, 'product_view', '{"product_id": 1, "sku": "LAPTOP001"}', 'sess_001'),
(1, 'add_to_cart', '{"product_id": 1, "quantity": 1, "price": 1999.99}', 'sess_001'),
(1, 'checkout_start', '{"order_id": null}', 'sess_001'),
(1, 'purchase', '{"order_id": 1, "total": 2159.99}', 'sess_001'),
(2, 'login', '{"method": "email"}', 'sess_002'),
(2, 'product_view', '{"product_id": 5, "sku": "PHONE001"}', 'sess_002'),
(3, 'search', '{"query": "ergonomic chair", "results": 12}', 'sess_003'),
(4, 'review_submitted', '{"product_id": 11, "rating": 4}', 'sess_005'),
(1, 'page_view', '{"page": "/orders", "duration": 90}', 'sess_004');

-- Reporting data
INSERT INTO reporting.daily_metrics (metric_date, total_users, active_users, new_users, total_orders, total_revenue, total_products, page_views) VALUES
('2024-10-01', 10, 8, 2, 5, 5439.76, 12, 150),
('2024-10-02', 10, 7, 0, 3, 3216.95, 12, 120),
('2024-10-03', 10, 9, 1, 2, 2178.98, 12, 180),
('2024-10-04', 10, 6, 0, 0, 0.00, 12, 90),
('2024-10-05', 10, 8, 0, 0, 0.00, 12, 140),
('2024-10-06', 10, 10, 0, 0, 0.00, 12, 200);

-- Archival data
INSERT INTO archival.user_activity_log (user_id, action, details, ip_address, user_agent) VALUES
(1, 'login', '{"method": "email", "success": true}', '192.168.1.100', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'),
(2, 'password_change', '{"old_password_hash": "xxx", "new_password_hash": "yyy"}', '192.168.1.101', 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)'),
(3, 'profile_update', '{"fields": ["first_name", "last_name"]}', '192.168.1.102', 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0)'),
(1, 'order_placed', '{"order_id": 1, "total": 2159.99}', '192.168.1.100', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'),
(4, 'review_submitted', '{"product_id": 11, "rating": 4}', '192.168.1.103', 'Mozilla/5.0 (X11; Linux x86_64)');

-- Create views for reporting
CREATE VIEW app.customer_summary AS
SELECT
    u.id,
    u.username,
    u.email,
    u.first_name,
    u.last_name,
    u.created_at,
    COUNT(DISTINCT o.id) as total_orders,
    COALESCE(SUM(o.total_amount), 0) as total_spent,
    MAX(o.created_at) as last_order_date,
    (SELECT COUNT(*) FROM app.reviews r WHERE r.user_id = u.id) as total_reviews,
    (SELECT AVG(rating) FROM app.reviews r WHERE r.user_id = u.id) as average_rating
FROM app.users u
LEFT JOIN app.orders o ON u.id = o.user_id AND o.status = 'completed'
GROUP BY u.id, u.username, u.email, u.first_name, u.last_name, u.created_at;

CREATE VIEW app.product_performance AS
SELECT
    p.id,
    p.sku,
    p.name,
    p.price,
    p.stock_quantity,
    COUNT(DISTINCT oi.id) as times_ordered,
    COALESCE(SUM(oi.quantity), 0) as total_quantity_sold,
    COALESCE(SUM(oi.total_price), 0) as total_revenue,
    AVG(CASE WHEN o.status = 'completed' THEN o.total_amount END) as avg_order_value,
    (SELECT AVG(rating) FROM app.reviews r WHERE r.product_id = p.id) as average_rating,
    (SELECT COUNT(*) FROM app.reviews r WHERE r.product_id = p.id) as review_count
FROM app.products p
LEFT JOIN app.order_items oi ON p.id = oi.product_id
LEFT JOIN app.orders o ON oi.order_id = o.id
GROUP BY p.id, p.sku, p.name, p.price, p.stock_quantity;

CREATE VIEW app.sales_analytics AS
SELECT
    DATE_TRUNC('day', o.created_at) as sale_date,
    COUNT(*) as order_count,
    SUM(o.total_amount) as total_revenue,
    AVG(o.total_amount) as avg_order_value,
    COUNT(DISTINCT o.user_id) as unique_customers,
    COUNT(DISTINCT oi.product_id) as unique_products
FROM app.orders o
LEFT JOIN app.order_items oi ON o.id = oi.order_id
WHERE o.status = 'completed'
GROUP BY DATE_TRUNC('day', o.created_at)
ORDER BY sale_date DESC;

-- Create functions
CREATE OR REPLACE FUNCTION app.get_customer_orders(p_user_id INTEGER, p_limit INTEGER DEFAULT 10)
RETURNS TABLE (
    order_id INTEGER,
    order_number VARCHAR,
    status VARCHAR,
    total_amount DECIMAL,
    created_at TIMESTAMP WITH TIME ZONE,
    item_count INTEGER
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        o.id,
        o.order_number,
        o.status,
        o.total_amount,
        o.created_at,
        COUNT(oi.id)
    FROM app.orders o
    LEFT JOIN app.order_items oi ON o.id = oi.order_id
    WHERE o.user_id = p_user_id
    GROUP BY o.id, o.order_number, o.status, o.total_amount, o.created_at
    ORDER BY o.created_at DESC
    LIMIT p_limit;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION app.get_product_recommendations(p_product_id INTEGER, p_limit INTEGER DEFAULT 5)
RETURNS TABLE (
    product_id INTEGER,
    product_name VARCHAR,
    category_name VARCHAR,
    recommendation_score DECIMAL
) AS $$
BEGIN
    RETURN QUERY
    WITH product_categories AS (
        SELECT c.id, c.name FROM app.categories c
        JOIN app.products p ON p.category_id = c.id
        WHERE p.id = p_product_id
    ),
    category_products AS (
        SELECT p.id, p.name
        FROM app.products p
        JOIN product_categories pc ON p.category_id = pc.id
        WHERE p.id != p_product_id AND p.is_active = true AND p.stock_quantity > 0
    ),
    order_patterns AS (
        SELECT oi.product_id, COUNT(*)::DECIMAL as frequency
        FROM app.order_items oi
        WHERE oi.order_id IN (
            SELECT order_id FROM app.order_items WHERE product_id = p_product_id
        ) AND oi.product_id != p_product_id
        GROUP BY oi.product_id
    )
    SELECT
        cp.id,
        cp.name,
        pc.name,
        COALESCE(op.frequency, 0) * 0.7 +
        (p.price::DECIMAL / 100) * 0.3 as score
    FROM category_products cp
    JOIN product_categories pc ON cp.category_id = pc.id
    JOIN app.products p ON cp.id = p.id
    LEFT JOIN order_patterns op ON cp.id = op.product_id
    ORDER BY score DESC
    LIMIT p_limit;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION app.calculate_inventory_value()
RETURNS TABLE (
    total_products INTEGER,
    total_items INTEGER,
    total_value DECIMAL,
    average_price DECIMAL
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        COUNT(*)::INTEGER,
        SUM(stock_quantity)::INTEGER,
        SUM(price * stock_quantity),
        AVG(price)
    FROM app.products
    WHERE is_active = true;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION app.get_daily_sales_summary(p_date DATE DEFAULT CURRENT_DATE)
RETURNS TABLE (
    total_orders INTEGER,
    total_revenue DECIMAL,
    total_customers INTEGER,
    avg_order_value DECIMAL,
    top_product VARCHAR,
    conversion_rate DECIMAL
) AS $$
BEGIN
    RETURN QUERY
    WITH daily_stats AS (
        SELECT
            COUNT(*) as orders,
            SUM(o.total_amount) as revenue,
            COUNT(DISTINCT o.user_id) as customers,
            AVG(o.total_amount) as avg_value
        FROM app.orders o
        WHERE DATE(o.created_at) = p_date AND o.status = 'completed'
    ),
    top_product AS (
        SELECT p.name
        FROM app.products p
        JOIN app.order_items oi ON p.id = oi.product_id
        JOIN app.orders o ON oi.order_id = o.id
        WHERE DATE(o.created_at) = p_date AND o.status = 'completed'
        GROUP BY p.id, p.name
        ORDER BY SUM(oi.quantity) DESC
        LIMIT 1
    ),
    sessions AS (
        SELECT COUNT(DISTINCT session_id) as total_sessions
        FROM analytics.page_views
        WHERE DATE(created_at) = p_date
    )
    SELECT
        ds.orders::INTEGER,
        ds.revenue,
        ds.customers::INTEGER,
        ds.avg_value,
        tp.name,
        CASE WHEN s.total_sessions > 0 THEN (ds.orders::DECIMAL / s.total_sessions) * 100 ELSE 0 END
    FROM daily_stats ds
    CROSS JOIN top_product tp
    CROSS JOIN sessions s;
END;
$$ LANGUAGE plpgsql;

-- Create stored procedures for data management
CREATE OR REPLACE FUNCTION app.archive_old_activities(p_days_old INTEGER DEFAULT 90)
RETURNS INTEGER AS $$
DECLARE
    archived_count INTEGER;
BEGIN
    INSERT INTO archival.user_activity_log (user_id, action, details, ip_address, user_agent, created_at)
    SELECT user_id, action, details, ip_address, user_agent, created_at
    FROM analytics.events
    WHERE created_at < CURRENT_DATE - INTERVAL '%s days'
        AND event_type IN ('login', 'logout', 'page_view');

    GET DIAGNOSTICS archived_count = ROW_COUNT;

    DELETE FROM analytics.events
    WHERE created_at < CURRENT_DATE - INTERVAL '%s days'
        AND event_type IN ('login', 'logout', 'page_view');

    RETURN archived_count;
END;
$$ LANGUAGE plpgsql;

-- Create trigger functions
CREATE OR REPLACE FUNCTION app.log_user_activity()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO archival.user_activity_log (user_id, action, details)
        VALUES (NEW.id, 'user_created', json_build_object('username', NEW.username));
        RETURN NEW;
    ELSIF TG_OP = 'UPDATE' THEN
        IF OLD.email != NEW.email THEN
            INSERT INTO archival.user_activity_log (user_id, action, details)
            VALUES (NEW.id, 'email_changed', json_build_object('old_email', OLD.email, 'new_email', NEW.email));
        END IF;
        RETURN NEW;
    END IF;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

-- Create triggers
CREATE TRIGGER log_user_activity_trigger
    AFTER INSERT OR UPDATE ON app.users
    FOR EACH ROW EXECUTE FUNCTION app.log_user_activity();

-- Set permissions
GRANT USAGE ON SCHEMA app TO postgres;
GRANT USAGE ON SCHEMA analytics TO postgres;
GRANT USAGE ON SCHEMA reporting TO postgres;
GRANT USAGE ON SCHEMA archival TO postgres;

GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA app TO postgres;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA analytics TO postgres;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA reporting TO postgres;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA archival TO postgres;

GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA app TO postgres;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA analytics TO postgres;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA reporting TO postgres;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA archival TO postgres;

GRANT ALL PRIVILEGES ON ALL FUNCTIONS IN SCHEMA app TO postgres;
GRANT ALL PRIVILEGES ON ALL FUNCTIONS IN SCHEMA analytics TO postgres;
GRANT ALL PRIVILEGES ON ALL FUNCTIONS IN SCHEMA reporting TO postgres;
GRANT ALL PRIVILEGES ON ALL FUNCTIONS IN SCHEMA archival TO postgres;

-- Create summary statistics
DO $$
DECLARE
    table_count INTEGER;
    view_count INTEGER;
    function_count INTEGER;
    index_count INTEGER;
    total_records INTEGER;
BEGIN
    -- Count objects
    SELECT COUNT(*) INTO table_count FROM information_schema.tables WHERE table_schema NOT IN ('information_schema', 'pg_catalog', 'pg_toast');
    SELECT COUNT(*) INTO view_count FROM information_schema.views WHERE table_schema NOT IN ('information_schema', 'pg_catalog');
    SELECT COUNT(*) INTO function_count FROM information_schema.routines WHERE routine_schema NOT IN ('information_schema', 'pg_catalog') AND routine_type = 'FUNCTION';
    SELECT COUNT(*) INTO index_count FROM pg_indexes WHERE schemaname NOT IN ('information_schema', 'pg_catalog');

    -- Count total records
    SELECT SUM(n_tup_ins) INTO total_records FROM pg_stat_user_tables;

    RAISE NOTICE '=== Database Setup Complete ===';
    RAISE NOTICE 'Tables: %', table_count;
    RAISE NOTICE 'Views: %', view_count;
    RAISE NOTICE 'Functions: %', function_count;
    RAISE NOTICE 'Indexes: %', index_count;
    RAISE NOTICE 'Total Records Inserted: %', total_records;
    RAISE NOTICE '=================================';
END $$;
EOF

    print_status "✓ Dummy database SQL script created"
}

# Execute database setup
execute_setup() {
    print_header "EXECUTING DATABASE SETUP"

    if [ "$USE_PSL" = true ]; then
        print_status "Executing SQL script using psql..."
        PGPASSWORD=$DB_PASSWORD psql -h $DB_HOST -p $DB_PORT -U $DB_USER -f dummy_database.sql
    else
        print_error "psql not available. Cannot execute setup automatically."
        exit 1
    fi
}

# Verify setup
verify_setup() {
    print_header "VERIFYING DATABASE SETUP"

    if [ "$USE_PSL" = true ]; then
        print_status "Verifying database creation..."

        # Check if database exists
        if PGPASSWORD=$DB_PASSWORD psql -h $DB_HOST -p $DB_PORT -U $DB_USER -d postgres -lqt | cut -d \| -f 1 | grep -qw "$DB_NAME"; then
            print_status "✓ Database '$DB_NAME' created successfully"
        else
            print_error "✗ Database '$DB_NAME' not found"
            return 1
        fi

        # Show table counts
        print_status "Database objects:"
        PGPASSWORD=$DB_PASSWORD psql -h $DB_HOST -p $DB_PORT -U $DB_USER -d $DB_NAME -c "
        SELECT
            schemaname,
            COUNT(*) as table_count
        FROM pg_tables
        WHERE schemaname NOT IN ('information_schema', 'pg_catalog', 'pg_toast')
        GROUP BY schemaname
        ORDER BY schemaname;"

        # Show record counts
        print_status "Record counts:"
        PGPASSWORD=$DB_PASSWORD psql -h $DB_HOST -p $DB_PORT -U $DB_USER -d $DB_NAME -c "
        SELECT
            'app.users' as table_name, COUNT(*) as row_count FROM app.users
        UNION ALL
        SELECT 'app.products', COUNT(*) FROM app.products
        UNION ALL
        SELECT 'app.orders', COUNT(*) FROM app.orders
        UNION ALL
        SELECT 'app.order_items', COUNT(*) FROM app.order_items
        UNION ALL
        SELECT 'app.reviews', COUNT(*) FROM app.reviews
        UNION ALL
        SELECT 'analytics.page_views', COUNT(*) FROM analytics.page_views
        UNION ALL
        SELECT 'analytics.events', COUNT(*) FROM analytics.events
        ORDER BY row_count DESC;"
    else
        print_status "Please verify the setup manually by connecting to the database"
    fi
}

# Show summary
show_summary() {
    print_header "SETUP SUMMARY"

    echo "Database Configuration:"
    echo "  • Host: $DB_HOST"
    echo "  • Port: $DB_PORT"
    echo "  • Database: $DB_NAME"
    echo "  • User: $DB_USER"
    echo
    echo "What was created:"
    echo "  ✓ Multiple schemas (app, analytics, reporting, archival)"
    echo "  ✓ 10+ tables with realistic data"
    echo "  ✓ 50+ test records across tables"
    echo "  ✓ 3+ views for reporting"
    echo "  ✓ 5+ functions and stored procedures"
    echo "  ✓ 20+ indexes for performance"
    echo "  ✓ Triggers for data integrity"
    echo
    print_status "✅ Dummy database is ready for migration testing!"
    echo
    echo "Next steps:"
    echo "1. Create a dump file: pg_dump -h $DB_HOST -p $DB_PORT -U $DB_USER -d $DB_NAME | gzip > migration_test_dump.sql.gz"
    echo "2. Test migration: ./migrate_database.sh -h <target_host> -f migration_test_dump.sql.gz -s <remote_server>"
    echo "3. Verify migration results"
}

# Main execution
main() {
    print_header "DUMMY DATABASE SETUP FOR MIGRATION TESTING"
    echo "Setting up comprehensive test database on $DB_HOST:$DB_PORT"
    echo "Timestamp: $(date)"
    echo

    test_connectivity
    create_dummy_database_sql
    execute_setup
    verify_setup
    show_summary

    print_header "SETUP COMPLETED"
}

# Run main function
main