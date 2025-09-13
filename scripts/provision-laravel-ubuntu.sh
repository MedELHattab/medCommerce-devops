#!/bin/bash

# =====================================================
# Laravel Web Server Provisioning - Ubuntu 22.04 LTS
# =====================================================

set -e  # Exit on any error

# Environment variables (passed from Vagrantfile)
LARAVEL_REPO=${LARAVEL_REPO:-"https://github.com/laravel/laravel.git"}
DB_HOST=${DB_HOST:-"192.168.56.20"}
DB_PORT=${DB_PORT:-"3306"}
DB_DATABASE=${DB_DATABASE:-"laravel_db"}
DB_USERNAME=${DB_USERNAME:-"laravel_user"}
DB_PASSWORD=${DB_PASSWORD:-"Laravel123!"}

# Local variables
LARAVEL_PATH="/var/www/laravel"
NGINX_AVAILABLE="/etc/nginx/sites-available"
NGINX_ENABLED="/etc/nginx/sites-enabled"

echo "=== Starting Laravel Web Server Provisioning ==="
echo "Repository: $LARAVEL_REPO"
echo "Database Host: $DB_HOST:$DB_PORT"

# =====================================================
# System Update and Basic Tools
# =====================================================
echo "Updating system packages..."
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get upgrade -y

echo "Installing essential tools..."
apt-get install -y curl wget git unzip tree htop nano vim net-tools software-properties-common

# =====================================================
# PHP 8.2 Installation
# =====================================================
echo "Installing PHP 8.2 and extensions..."

# Add PHP repository
add-apt-repository ppa:ondrej/php -y
apt-get update

# Install PHP and required extensions for Laravel
apt-get install -y \
    php8.2 \
    php8.2-fpm \
    php8.2-cli \
    php8.2-common \
    php8.2-mysql \
    php8.2-zip \
    php8.2-gd \
    php8.2-mbstring \
    php8.2-curl \
    php8.2-xml \
    php8.2-bcmath \
    php8.2-intl \
    php8.2-readline \
    php8.2-tokenizer \
    php8.2-ctype \
    php8.2-pdo

echo "PHP version installed:"
php --version

# =====================================================
# Composer Installation
# =====================================================
echo "Installing Composer..."

# Download and install Composer
curl -sS https://getcomposer.org/installer | php -- --install-dir=/usr/local/bin --filename=composer

# Verify Composer installation
echo "Composer version:"
composer --version

# =====================================================
# Node.js and NPM Installation (for Laravel Mix)
# =====================================================
echo "Installing Node.js and NPM..."

# Install Node.js 18.x LTS
curl -fsSL https://deb.nodesource.com/setup_18.x | sudo -E bash -
apt-get install -y nodejs

echo "Node.js version:"
node --version
echo "NPM version:"
npm --version

# =====================================================
# Nginx Installation and Configuration
# =====================================================
echo "Installing and configuring Nginx..."

apt-get install -y nginx

# Start and enable Nginx
systemctl start nginx
systemctl enable nginx

# Create Laravel Nginx configuration
cat > $NGINX_AVAILABLE/laravel << 'EOF'
server {
    listen 80;
    listen [::]:80;
    
    root /var/www/laravel/public;
    index index.php index.html index.htm;
    
    server_name _;

    # Laravel specific configuration
    location / {
        try_files $uri $uri/ /index.php?$query_string;
    }

    # Handle PHP files
    location ~ \.php$ {
        include snippets/fastcgi-php.conf;
        fastcgi_pass unix:/var/run/php/php8.2-fpm.sock;
        fastcgi_param SCRIPT_FILENAME $document_root$fastcgi_script_name;
        include fastcgi_params;
    }

    # Deny access to hidden files
    location ~ /\. {
        deny all;
    }

    # Handle static files
    location ~* \.(js|css|png|jpg|jpeg|gif|ico|svg)$ {
        expires 1y;
        add_header Cache-Control "public, immutable";
        try_files $uri =404;
    }

    # API routes (if needed)
    location /api {
        try_files $uri $uri/ /index.php?$query_string;
    }

    # Status page for monitoring
    location /nginx-status {
        stub_status on;
        access_log off;
        allow 192.168.56.0/24;
        allow 127.0.0.1;
        deny all;
    }
}
EOF

# Enable Laravel site and disable default
ln -sf $NGINX_AVAILABLE/laravel $NGINX_ENABLED/
rm -f $NGINX_ENABLED/default

# Test Nginx configuration
nginx -t

# =====================================================
# Laravel Application Setup
# =====================================================
echo "Setting up Laravel application..."

# Check if Laravel is already cloned in shared folder
if [ -f "$LARAVEL_PATH/artisan" ]; then
    echo "Laravel application found in shared folder - using existing installation"
    cd $LARAVEL_PATH
else
    echo "Cloning Laravel from: $LARAVEL_REPO into shared folder"
    # Clone directly into the shared folder (which is mounted at /var/www/laravel)
    git clone $LARAVEL_REPO /tmp/laravel-clone
    
    # Copy files from temp location to shared folder
    cp -r /tmp/laravel-clone/* $LARAVEL_PATH/
    cp -r /tmp/laravel-clone/.* $LARAVEL_PATH/ 2>/dev/null || true
    
    # Clean up temp clone
    rm -rf /tmp/laravel-clone
    
    cd $LARAVEL_PATH
fi

# Set proper ownership for web server files
chown -R www-data:www-data $LARAVEL_PATH
chmod -R 755 $LARAVEL_PATH

# Install Composer dependencies
echo "Installing Composer dependencies..."
sudo -u www-data composer install --no-dev --optimize-autoloader

# Create .env file from example
sudo -u www-data cp .env.example .env

# Configure Laravel environment
cat > .env << EOF
APP_NAME=DevOpsLaravel
APP_ENV=production
APP_KEY=
APP_DEBUG=false
APP_URL=http://192.168.56.10

LOG_CHANNEL=stack
LOG_DEPRECATIONS_CHANNEL=null
LOG_LEVEL=debug

DB_CONNECTION=mysql
DB_HOST=$DB_HOST
DB_PORT=$DB_PORT
DB_DATABASE=$DB_DATABASE
DB_USERNAME=$DB_USERNAME
DB_PASSWORD=$DB_PASSWORD

BROADCAST_DRIVER=log
CACHE_DRIVER=file
FILESYSTEM_DISK=local
QUEUE_CONNECTION=sync
SESSION_DRIVER=file
SESSION_LIFETIME=120

MEMCACHED_HOST=127.0.0.1

REDIS_HOST=127.0.0.1
REDIS_PASSWORD=null
REDIS_PORT=6379

MAIL_MAILER=smtp
MAIL_HOST=mailhog
MAIL_PORT=1025
MAIL_USERNAME=null
MAIL_PASSWORD=null
MAIL_ENCRYPTION=null
MAIL_FROM_ADDRESS="hello@example.com"
MAIL_FROM_NAME="\${APP_NAME}"

AWS_ACCESS_KEY_ID=
AWS_SECRET_ACCESS_KEY=
AWS_DEFAULT_REGION=us-east-1
AWS_BUCKET=
AWS_USE_PATH_STYLE_ENDPOINT=false

PUSHER_APP_ID=
PUSHER_APP_KEY=
PUSHER_APP_SECRET=
PUSHER_HOST=
PUSHER_PORT=443
PUSHER_SCHEME=https
PUSHER_APP_CLUSTER=mt1

VITE_PUSHER_APP_KEY="\${PUSHER_APP_KEY}"
VITE_PUSHER_HOST="\${PUSHER_HOST}"
VITE_PUSHER_PORT="\${PUSHER_PORT}"
VITE_PUSHER_SCHEME="\${PUSHER_SCHEME}"
VITE_PUSHER_APP_CLUSTER="\${PUSHER_APP_CLUSTER}"
EOF

# Generate application key
echo "Generating Laravel application key..."
sudo -u www-data php artisan key:generate

# Set proper permissions for Laravel
chown -R www-data:www-data $LARAVEL_PATH
chmod -R 755 $LARAVEL_PATH
chmod -R 775 $LARAVEL_PATH/storage
chmod -R 775 $LARAVEL_PATH/bootstrap/cache

# =====================================================
# Install Node.js Dependencies (with proper permissions)
# =====================================================
if [ -f "$LARAVEL_PATH/package.json" ]; then
    echo "Installing NPM dependencies with proper permissions..."
    cd $LARAVEL_PATH
    
    # Fix NPM cache permissions issue
    if [ -d "/var/www/.npm" ]; then
        echo "Fixing NPM cache permissions..."
        chown -R www-data:www-data /var/www/.npm
    fi
    
    # Create npm cache directory with correct permissions
    sudo -u www-data mkdir -p /var/www/.npm
    
    # Install dependencies as www-data user
    echo "Installing NPM packages..."
    sudo -u www-data npm install --cache /var/www/.npm 2>/dev/null || {
        echo "NPM install failed, trying with cache clear..."
        rm -rf /var/www/.npm
        sudo -u www-data mkdir -p /var/www/.npm
        sudo -u www-data npm install --cache /var/www/.npm
    }
    
    # Build assets if install succeeded
    if [ $? -eq 0 ]; then
        echo "Building Laravel assets..."
        sudo -u www-data npm run build 2>/dev/null || {
            echo "Build failed, trying development build..."
            sudo -u www-data npm run dev 2>/dev/null || echo "Asset build skipped - will work without compiled assets"
        }
    else
        echo "NPM install failed - Laravel will work without compiled assets"
    fi
else
    echo "No package.json found - skipping NPM dependencies"
fi

# =====================================================
# PHP-FPM Configuration
# =====================================================
echo "Configuring PHP-FPM..."

# Configure PHP-FPM for better Laravel performance
cat >> /etc/php/8.2/fpm/pool.d/www.conf << 'EOF'

; Laravel optimizations
php_admin_value[memory_limit] = 256M
php_admin_value[max_execution_time] = 300
php_admin_value[max_input_vars] = 3000
php_admin_value[post_max_size] = 50M
php_admin_value[upload_max_filesize] = 50M
EOF

# Restart PHP-FPM
systemctl restart php8.2-fpm
systemctl enable php8.2-fpm

# =====================================================
# Firewall Configuration
# =====================================================
echo "Configuring firewall..."
ufw --force enable
ufw allow ssh
ufw allow 80/tcp
ufw allow 8000/tcp  # For Laravel dev server
ufw allow from 192.168.56.0/24

# =====================================================
# Create Laravel Database Migration Script
# =====================================================
cat > /usr/local/bin/laravel-migrate.sh << 'EOF'
#!/bin/bash
# Laravel database migration script

cd /var/www/laravel

# Wait for database to be ready
echo "Waiting for database connection..."
for i in {1..30}; do
    if php artisan migrate:status > /dev/null 2>&1; then
        echo "Database connection successful!"
        break
    fi
    echo "Attempt $i: Database not ready, waiting..."
    sleep 5
done

# Run migrations
echo "Running Laravel migrations..."
php artisan migrate --force

# Seed database (if seeders exist)
if [ -f "database/seeders/DatabaseSeeder.php" ]; then
    echo "Running database seeders..."
    php artisan db:seed --force
fi

echo "Laravel database setup completed!"
EOF

chmod +x /usr/local/bin/laravel-migrate.sh

# =====================================================
# Laravel Development Server Script (optional)
# =====================================================
cat > /usr/local/bin/laravel-serve.sh << 'EOF'
#!/bin/bash
# Laravel development server

cd /var/www/laravel
php artisan serve --host=0.0.0.0 --port=8000
EOF

chmod +x /usr/local/bin/laravel-serve.sh

# =====================================================
# Monitoring and Log Rotation
# =====================================================
echo "Setting up monitoring and logs..."

# Create log rotation for Laravel logs
cat > /etc/logrotate.d/laravel << 'EOF'
/var/www/laravel/storage/logs/*.log {
    daily
    missingok
    rotate 52
    compress
    notifempty
    create 644 www-data www-data
    copytruncate
}
EOF

# Create monitoring script
cat > /usr/local/bin/laravel-monitor.sh << 'EOF'
#!/bin/bash
# Laravel monitoring script

LOG_FILE="/var/log/laravel-monitor.log"
LARAVEL_PATH="/var/www/laravel"

cd $LARAVEL_PATH

# Check application status
if curl -s -o /dev/null -w "%{http_code}" http://localhost/ | grep -q "200"; then
    echo "$(date): Laravel application - OK" >> $LOG_FILE
else
    echo "$(date): Laravel application - ERROR" >> $LOG_FILE
fi

# Check database connectivity
if php artisan migrate:status > /dev/null 2>&1; then
    echo "$(date): Database connection - OK" >> $LOG_FILE
else
    echo "$(date): Database connection - ERROR" >> $LOG_FILE
fi
EOF

chmod +x /usr/local/bin/laravel-monitor.sh

# Add to crontab
(crontab -l 2>/dev/null; echo "*/5 * * * * /usr/local/bin/laravel-monitor.sh") | crontab -

# =====================================================
# Reload Nginx
# =====================================================
echo "Reloading Nginx..."
systemctl reload nginx

# =====================================================
# Final Status Check
# =====================================================
echo "Running final validation checks..."

# Check services
services=("nginx" "php8.2-fpm")
for service in "${services[@]}"; do
    if systemctl is-active --quiet $service; then
        echo "✅ $service is running"
    else
        echo "❌ $service is not running"
        systemctl status $service
    fi
done

# Check PHP
if php --version > /dev/null 2>&1; then
    echo "✅ PHP is working: $(php --version | head -n1)"
else
    echo "❌ PHP is not working"
fi

# Check Composer
if composer --version > /dev/null 2>&1; then
    echo "✅ Composer is working: $(composer --version)"
else
    echo "❌ Composer is not working"
fi

# Check Laravel installation
if [ -f "$LARAVEL_PATH/artisan" ]; then
    echo "✅ Laravel application installed"
    cd $LARAVEL_PATH
    echo "Laravel version: $(php artisan --version)"
else
    echo "❌ Laravel application not found"
fi

# =====================================================
# Installation Summary
# =====================================================
echo ""
echo "=== Laravel Web Server Provisioning Complete ==="
echo "✅ PHP 8.2 installed with all Laravel extensions"
echo "✅ Composer installed and configured"
echo "✅ Node.js and NPM installed"
echo "✅ Nginx configured for Laravel"
echo "✅ Laravel application cloned and configured"
echo "✅ Environment file (.env) configured"
echo "✅ Application key generated"
echo "✅ Permissions set correctly"
echo "✅ Monitoring scripts installed"
echo ""
echo "Access Information:"
echo "- Laravel App: http://$(hostname -I | awk '{print $2}')/"
echo "- Laravel App (forwarded): http://localhost:8080/"
echo "- Laravel Dev Server: http://localhost:8000/ (manual start)"
echo "- Nginx Status: http://$(hostname -I | awk '{print $2}')/nginx-status"
echo ""
echo "Laravel Commands:"
echo "- Migrate DB: sudo /usr/local/bin/laravel-migrate.sh"
echo "- Dev Server: sudo /usr/local/bin/laravel-serve.sh"
echo "- Artisan: cd /var/www/laravel && php artisan [command]"
echo ""
echo "Next: Wait for database provisioning to complete, then run migrations"