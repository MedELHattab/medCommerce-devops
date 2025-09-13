#!/bin/bash

# =====================================================
# MySQL Database Server for Laravel - CentOS 9 Stream
# =====================================================

set -e  # Exit on any error

# Environment variables (passed from Vagrantfile)
DB_ROOT_PASSWORD=${DB_ROOT_PASSWORD:-"RootPass123!"}
LARAVEL_DB_NAME=${LARAVEL_DB_NAME:-"laravel_db"}
LARAVEL_DB_USER=${LARAVEL_DB_USER:-"laravel_user"}
LARAVEL_DB_PASSWORD=${LARAVEL_DB_PASSWORD:-"Laravel123!"}
WEB_SERVER_IP=${WEB_SERVER_IP:-"192.168.56.10"}

echo "=== Starting MySQL Server Provisioning for Laravel ==="
echo "Database: $LARAVEL_DB_NAME"
echo "User: $LARAVEL_DB_USER"
echo "Web Server IP: $WEB_SERVER_IP"

# =====================================================
# System Update and Basic Tools
# =====================================================
echo "Updating system packages..."
dnf update -y

echo "Installing essential tools..."
dnf install -y curl wget git tree nano vim net-tools epel-release

# Install htop from EPEL (Extra Packages for Enterprise Linux)
echo "Installing additional monitoring tools..."
dnf install -y htop 2>/dev/null || {
    echo "htop not available, installing alternative monitoring tools..."
    dnf install -y top procps-ng
}

# =====================================================
# MySQL 8.0 Installation
# =====================================================
echo "Installing MySQL 8.0..."
dnf install -y mysql-server mysql

echo "Starting and enabling MySQL..."
systemctl start mysqld
systemctl enable mysqld

# Wait for MySQL to be ready
echo "Waiting for MySQL to be ready..."
for i in {1..30}; do
    if systemctl is-active --quiet mysqld; then
        echo "MySQL is running!"
        break
    fi
    echo "Attempt $i: MySQL not ready, waiting..."
    sleep 2
done

# =====================================================
# MySQL Security Configuration
# =====================================================
echo "Configuring MySQL security and root password..."

# Set root password and secure installation
mysql <<EOF
-- Set root password
ALTER USER 'root'@'localhost' IDENTIFIED BY '$DB_ROOT_PASSWORD';

-- Remove anonymous users
DELETE FROM mysql.user WHERE User='';

-- Remove remote root login (except from private network)
DELETE FROM mysql.user WHERE User='root' AND Host NOT IN ('localhost', '127.0.0.1', '::1');

-- Remove test database
DROP DATABASE IF EXISTS test;
DELETE FROM mysql.db WHERE Db='test' OR Db='test\\_%';

-- Apply changes
FLUSH PRIVILEGES;
EOF

echo "MySQL security configuration completed"

# =====================================================
# Laravel Database and User Creation
# =====================================================
echo "Creating Laravel database and user..."

mysql -u root -p$DB_ROOT_PASSWORD <<EOF
-- Create Laravel database with proper charset
CREATE DATABASE IF NOT EXISTS $LARAVEL_DB_NAME 
    CHARACTER SET utf8mb4 
    COLLATE utf8mb4_unicode_ci;

-- Create Laravel user for local access
CREATE USER IF NOT EXISTS '$LARAVEL_DB_USER'@'localhost' 
    IDENTIFIED BY '$LARAVEL_DB_PASSWORD';

-- Create Laravel user for web server access  
CREATE USER IF NOT EXISTS '$LARAVEL_DB_USER'@'$WEB_SERVER_IP' 
    IDENTIFIED BY '$LARAVEL_DB_PASSWORD';

-- Create Laravel user for private network access
CREATE USER IF NOT EXISTS '$LARAVEL_DB_USER'@'192.168.56.%' 
    IDENTIFIED BY '$LARAVEL_DB_PASSWORD';

-- Grant full privileges on Laravel database
GRANT ALL PRIVILEGES ON $LARAVEL_DB_NAME.* TO '$LARAVEL_DB_USER'@'localhost';
GRANT ALL PRIVILEGES ON $LARAVEL_DB_NAME.* TO '$LARAVEL_DB_USER'@'$WEB_SERVER_IP';
GRANT ALL PRIVILEGES ON $LARAVEL_DB_NAME.* TO '$LARAVEL_DB_USER'@'192.168.56.%';

-- Create root user for remote management (development only)
CREATE USER IF NOT EXISTS 'root'@'192.168.56.%' 
    IDENTIFIED BY '$DB_ROOT_PASSWORD';
GRANT ALL PRIVILEGES ON *.* TO 'root'@'192.168.56.%' WITH GRANT OPTION;

-- Apply all changes
FLUSH PRIVILEGES;

-- Verify created users
SELECT User, Host FROM mysql.user WHERE User IN ('$LARAVEL_DB_USER', 'root') ORDER BY User, Host;

-- Show created databases
SHOW DATABASES;
EOF

# =====================================================
# Laravel-Specific Database Configuration
# =====================================================
echo "Creating Laravel-specific database tables..."

# Create initial Laravel tables (these will be used by Laravel migrations)
mysql -u root -p$DB_ROOT_PASSWORD $LARAVEL_DB_NAME <<EOF
-- Create users table (Laravel default)
CREATE TABLE IF NOT EXISTS users (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    email_verified_at TIMESTAMP NULL,
    password VARCHAR(255) NOT NULL,
    remember_token VARCHAR(100) NULL,
    created_at TIMESTAMP NULL,
    updated_at TIMESTAMP NULL,
    INDEX users_email_index (email)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Create password_reset_tokens table (Laravel 10+)
CREATE TABLE IF NOT EXISTS password_reset_tokens (
    email VARCHAR(255) PRIMARY KEY,
    token VARCHAR(255) NOT NULL,
    created_at TIMESTAMP NULL,
    INDEX password_reset_tokens_email_index (email)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Create failed_jobs table (Laravel default)
CREATE TABLE IF NOT EXISTS failed_jobs (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    uuid VARCHAR(255) UNIQUE NOT NULL,
    connection TEXT NOT NULL,
    queue TEXT NOT NULL,
    payload LONGTEXT NOT NULL,
    exception LONGTEXT NOT NULL,
    failed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX failed_jobs_uuid_unique (uuid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Create personal_access_tokens table (Laravel Sanctum)
CREATE TABLE IF NOT EXISTS personal_access_tokens (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    tokenable_type VARCHAR(255) NOT NULL,
    tokenable_id BIGINT UNSIGNED NOT NULL,
    name VARCHAR(255) NOT NULL,
    token VARCHAR(64) UNIQUE NOT NULL,
    abilities TEXT NULL,
    last_used_at TIMESTAMP NULL,
    expires_at TIMESTAMP NULL,
    created_at TIMESTAMP NULL,
    updated_at TIMESTAMP NULL,
    INDEX personal_access_tokens_tokenable_type_tokenable_id_index (tokenable_type, tokenable_id),
    INDEX personal_access_tokens_token_unique (token)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Insert a demo user (password is 'password' hashed with bcrypt)
INSERT INTO users (name, email, password, email_verified_at, created_at, updated_at) VALUES
('Admin User', 'admin@laravel.test', '$2y$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', NOW(), NOW(), NOW()),
('Demo User', 'demo@laravel.test', '$2y$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', NOW(), NOW(), NOW())
ON DUPLICATE KEY UPDATE updated_at = NOW();
EOF

# =====================================================
# MySQL Configuration for Laravel
# =====================================================
echo "Optimizing MySQL configuration for Laravel..."

# Backup original config
cp /etc/my.cnf /etc/my.cnf.backup

# Create optimized MySQL configuration for Laravel
cat > /etc/my.cnf << 'EOF'
[mysqld]
datadir=/var/lib/mysql
socket=/var/lib/mysql/mysql.sock
log-error=/var/log/mysqld.log
pid-file=/var/run/mysqld/mysqld.pid

# Network configuration
bind-address = 0.0.0.0
port = 3306

# Character set configuration (Laravel requirement)
character-set-server = utf8mb4
collation-server = utf8mb4_unicode_ci
init_connect = 'SET NAMES utf8mb4'

# Laravel optimizations
max_connections = 100
max_allowed_packet = 64M
innodb_buffer_pool_size = 512M
innodb_log_file_size = 128M
innodb_flush_log_at_trx_commit = 1
innodb_lock_wait_timeout = 120

# Query cache (helps with repeated queries)
query_cache_type = 1
query_cache_size = 32M
query_cache_limit = 2M

# Slow query log (for Laravel debugging)
slow_query_log = 1
slow_query_log_file = /var/log/mysql-slow.log
long_query_time = 2

# Binary logging (for replication if needed)
server-id = 1
log-bin = mysql-bin
binlog_format = MIXED
expire_logs_days = 7

# Security settings
skip_name_resolve = 1
sql_mode = STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_AUTO_CREATE_USER,NO_ENGINE_SUBSTITUTION

[mysql]
default-character-set = utf8mb4

[client]
default-character-set = utf8mb4
EOF

# Restart MySQL to apply new configuration
echo "Restarting MySQL with new configuration..."
systemctl restart mysqld

# Verify MySQL is running with new config
if systemctl is-active --quiet mysqld; then
    echo "✅ MySQL restarted successfully"
else
    echo "❌ MySQL failed to restart, checking logs..."
    journalctl -u mysqld --no-pager -n 20
    exit 1
fi

# =====================================================
# Firewall Configuration
# =====================================================
echo "Configuring firewall for Laravel..."

# Start and enable firewalld
systemctl start firewalld
systemctl enable firewalld

# Allow MySQL from private network
firewall-cmd --permanent --zone=public --add-rich-rule="rule family='ipv4' source address='192.168.56.0/24' port protocol='tcp' port='3306' accept"
firewall-cmd --permanent --zone=public --add-service=ssh
firewall-cmd --reload

echo "Firewall configured - MySQL accessible from 192.168.56.0/24"

# =====================================================
# Laravel Database Backup Configuration
# =====================================================
echo "Setting up Laravel database backup system..."

# Create backup directory
mkdir -p /var/backups/mysql/laravel

# Create Laravel-specific backup script
cat > /usr/local/bin/laravel-backup.sh << EOF
#!/bin/bash
# Laravel database backup script

BACKUP_DIR="/var/backups/mysql/laravel"
DB_NAME="$LARAVEL_DB_NAME"
DB_USER="$LARAVEL_DB_USER"
DB_PASSWORD="$LARAVEL_DB_PASSWORD"
DATE=\$(date +%Y%m%d_%H%M%S)
BACKUP_FILE="\${DB_NAME}_\${DATE}.sql"

# Create backup with Laravel-specific options
mysqldump -u \$DB_USER -p\$DB_PASSWORD \\
    --single-transaction \\
    --routines \\
    --triggers \\
    --events \\
    --hex-blob \\
    --default-character-set=utf8mb4 \\
    \$DB_NAME > \$BACKUP_DIR/\$BACKUP_FILE

# Compress the backup
gzip \$BACKUP_DIR/\$BACKUP_FILE

# Keep only last 7 days of backups
find \$BACKUP_DIR -name "\${DB_NAME}_*.sql.gz" -type f -mtime +7 -delete

# Log the backup
echo "\$(date): Laravel DB backup completed - \${BACKUP_FILE}.gz" >> /var/log/laravel-backup.log

# Verify backup integrity
if [ -f "\$BACKUP_DIR/\${BACKUP_FILE}.gz" ]; then
    SIZE=\$(stat -c%s "\$BACKUP_DIR/\${BACKUP_FILE}.gz")
    echo "\$(date): Backup size: \${SIZE} bytes" >> /var/log/laravel-backup.log
else
    echo "\$(date): ERROR - Backup file not created!" >> /var/log/laravel-backup.log
fi
EOF

chmod +x /usr/local/bin/laravel-backup.sh

# Add to crontab for daily backups at 3 AM
(crontab -l 2>/dev/null; echo "0 3 * * * /usr/local/bin/laravel-backup.sh") | crontab -

# =====================================================
# Laravel Database Monitoring
# =====================================================
echo "Setting up Laravel database monitoring..."

cat > /usr/local/bin/laravel-db-monitor.sh << 'EOF'
#!/bin/bash
# Laravel database monitoring script

DB_NAME="$LARAVEL_DB_NAME"
DB_USER="$LARAVEL_DB_USER" 
DB_PASSWORD="$LARAVEL_DB_PASSWORD"
LOG_FILE="/var/log/laravel-db-monitor.log"

# Test database connection
if mysql -u $DB_USER -p$DB_PASSWORD $DB_NAME -e "SELECT 1;" > /dev/null 2>&1; then
    echo "$(date): Laravel DB connection - OK" >> $LOG_FILE
else
    echo "$(date): Laravel DB connection - ERROR" >> $LOG_FILE
fi

# Check database size
DB_SIZE=$(mysql -u $DB_USER -p$DB_PASSWORD $DB_NAME -e "
SELECT ROUND(SUM(data_length + index_length) / 1024 / 1024, 2) AS 'DB Size (MB)'
FROM information_schema.tables 
WHERE table_schema='$DB_NAME';" 2>/dev/null | tail -n1)

echo "$(date): Laravel DB size: ${DB_SIZE} MB" >> $LOG_FILE

# Check table counts
USER_COUNT=$(mysql -u $DB_USER -p$DB_PASSWORD $DB_NAME -e "SELECT COUNT(*) FROM users;" 2>/dev/null | tail -n1)
echo "$(date): Users table count: $USER_COUNT" >> $LOG_FILE

# Check for long-running queries
LONG_QUERIES=$(mysql -u root -p$DB_ROOT_PASSWORD -e "
SELECT COUNT(*) FROM information_schema.processlist 
WHERE command != 'Sleep' AND time > 30;" 2>/dev/null | tail -n1)

if [ "$LONG_QUERIES" -gt "0" ]; then
    echo "$(date): WARNING - $LONG_QUERIES long-running queries detected" >> $LOG_FILE
fi
EOF

chmod +x /usr/local/bin/laravel-db-monitor.sh

# Add to crontab for monitoring every 10 minutes
(crontab -l 2>/dev/null; echo "*/10 * * * * /usr/local/bin/laravel-db-monitor.sh") | crontab -

# =====================================================
# Connection Test Script
# =====================================================
cat > /usr/local/bin/test-laravel-connection.sh << EOF
#!/bin/bash
# Test Laravel database connection

echo "=== Laravel Database Connection Test ==="
echo ""

# Test local connection
echo "Testing local connection..."
if mysql -u $LARAVEL_DB_USER -p$LARAVEL_DB_PASSWORD $LARAVEL_DB_NAME -e "SELECT 'Local connection successful!' as Status;"; then
    echo "✅ Local connection working"
else
    echo "❌ Local connection failed"
fi

echo ""

# Test remote connection (from web server)
echo "Testing remote connection from web server ($WEB_SERVER_IP)..."
echo "Command for web server:"
echo "mysql -h 192.168.56.20 -u $LARAVEL_DB_USER -p$LARAVEL_DB_PASSWORD $LARAVEL_DB_NAME"

echo ""

# Show database info
echo "=== Database Information ==="
mysql -u $LARAVEL_DB_USER -p$LARAVEL_DB_PASSWORD $LARAVEL_DB_NAME -e "
SELECT 'Database Name' as Info, DATABASE() as Value
UNION ALL
SELECT 'Server Version', VERSION()
UNION ALL  
SELECT 'Total Tables', COUNT(*)
FROM information_schema.tables 
WHERE table_schema = '$LARAVEL_DB_NAME'
UNION ALL
SELECT 'Character Set', DEFAULT_CHARACTER_SET_NAME
FROM information_schema.SCHEMATA 
WHERE SCHEMA_NAME = '$LARAVEL_DB_NAME';"

echo ""
echo "=== Available Tables ==="
mysql -u $LARAVEL_DB_USER -p$LARAVEL_DB_PASSWORD $LARAVEL_DB_NAME -e "SHOW TABLES;"

echo ""
echo "=== Sample Data ==="
mysql -u $LARAVEL_DB_USER -p$LARAVEL_DB_PASSWORD $LARAVEL_DB_NAME -e "
SELECT id, name, email, created_at 
FROM users 
ORDER BY created_at DESC 
LIMIT 5;"
EOF

chmod +x /usr/local/bin/test-laravel-connection.sh

# =====================================================
# Final Validation Tests
# =====================================================
echo "Running final validation tests..."

# Test MySQL service
if systemctl is-active --quiet mysqld; then
    echo "✅ MySQL service is running"
else
    echo "❌ MySQL service is not running"
    systemctl status mysqld
    exit 1
fi

# Test database connection
if mysql -u root -p$DB_ROOT_PASSWORD -e "SHOW DATABASES;" | grep -q $LARAVEL_DB_NAME; then
    echo "✅ Laravel database '$LARAVEL_DB_NAME' exists"
else
    echo "❌ Laravel database connection failed"
    exit 1
fi

# Test Laravel user permissions
if mysql -u $LARAVEL_DB_USER -p$LARAVEL_DB_PASSWORD $LARAVEL_DB_NAME -e "SELECT COUNT(*) FROM users;" > /dev/null 2>&1; then
    USER_COUNT=$(mysql -u $LARAVEL_DB_USER -p$LARAVEL_DB_PASSWORD $LARAVEL_DB_NAME -e "SELECT COUNT(*) FROM users;" | tail -n1)
    echo "✅ Laravel user can access database (Users: $USER_COUNT)"
else
    echo "❌ Laravel user cannot access database"
    exit 1
fi

# Test network connectivity
if netstat -tlnp | grep -q :3306; then
    echo "✅ MySQL listening on port 3306"
else
    echo "❌ MySQL not listening on port 3306"
    exit 1
fi

# =====================================================
# Save Connection Information
# =====================================================
cat > /home/vagrant/laravel-connection-info.txt << EOF
=== Laravel Database Connection Information ===
Date: $(date)

Database Configuration:
- Database Name: $LARAVEL_DB_NAME
- Database User: $LARAVEL_DB_USER  
- Database Password: $LARAVEL_DB_PASSWORD
- Root Password: $DB_ROOT_PASSWORD

Network Access:
- Internal IP: 192.168.56.20:3306
- External Port: localhost:3307 (from host machine)
- Web Server IP: $WEB_SERVER_IP

Laravel .env Configuration:
DB_CONNECTION=mysql
DB_HOST=192.168.56.20
DB_PORT=3306
DB_DATABASE=$LARAVEL_DB_NAME
DB_USERNAME=$LARAVEL_DB_USER
DB_PASSWORD=$LARAVEL_DB_PASSWORD

Connection Commands:
# From web server (internal):
mysql -h 192.168.56.20 -u $LARAVEL_DB_USER -p$LARAVEL_DB_PASSWORD $LARAVEL_DB_NAME

# From host machine (external):
mysql -h localhost -P 3307 -u root -p$DB_ROOT_PASSWORD

# Test connection:
sudo /usr/local/bin/test-laravel-connection.sh

Useful Commands:
- Manual backup: sudo /usr/local/bin/laravel-backup.sh
- View logs: sudo tail -f /var/log/mysqld.log
- Monitor DB: sudo tail -f /var/log/laravel-db-monitor.log
- Check status: sudo systemctl status mysqld

Initial Users Created:
- admin@laravel.test (password: password)
- demo@laravel.test (password: password)

Security Notes:
- Change default passwords in production
- Database only accessible from private network (192.168.56.0/24)  
- Firewall configured for Laravel requirements
- Automated backups configured (daily at 3 AM)
- Monitoring enabled (every 10 minutes)

Laravel Migration Command (run from web server):
cd /var/www/laravel && php artisan migrate
EOF

chown vagrant:vagrant /home/vagrant/laravel-connection-info.txt

# =====================================================
# Installation Summary
# =====================================================
echo ""
echo "=== Laravel MySQL Database Server Provisioning Complete ==="
echo "✅ MySQL 8.0 installed and configured for Laravel"
echo "✅ Database '$LARAVEL_DB_NAME' created with UTF8MB4 charset"
echo "✅ Laravel user '$LARAVEL_DB_USER' created with proper permissions"
echo "✅ Initial Laravel tables created"
echo "✅ Demo users inserted (admin@laravel.test, demo@laravel.test)"
echo "✅ Remote access configured for web server"
echo "✅ Automated backups configured (daily at 3 AM)"  
echo "✅ Database monitoring enabled (every 10 minutes)"
echo "✅ Firewall configured for private network access"
echo "✅ MySQL optimized for Laravel performance"
echo ""
echo "Connection Information:"
echo "- Internal: mysql -h 192.168.56.20 -u $LARAVEL_DB_USER -p$LARAVEL_DB_PASSWORD $LARAVEL_DB_NAME"
echo "- External: mysql -h localhost -P 3307 -u root -p$DB_ROOT_PASSWORD"
echo "- Users in database: $USER_COUNT"
echo ""
echo "Next Steps:"
echo "1. Wait for web server provisioning to complete"
echo "2. SSH to web server: vagrant ssh web-server"
echo "3. Run Laravel migrations: sudo /usr/local/bin/laravel-migrate.sh"
echo "4. Access Laravel app: http://localhost:8080/"
echo ""
echo "Connection details saved in: /home/vagrant/laravel-connection-info.txt"