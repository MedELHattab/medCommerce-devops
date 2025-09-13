# -*- mode: ruby -*-
# vi: set ft=ruby :

# Configuration variables
WEB_IP = "192.168.56.10"
DB_IP = "192.168.56.20"
DB_PORT_HOST = 3307
DB_PORT_GUEST = 3306

# Laravel GitHub repository 
LARAVEL_REPO = "https://github.com/MedELHattab/MedCommerce.git"

Vagrant.configure("2") do |config|
  
  # =====================================================
  # LARAVEL WEB SERVER - Ubuntu 22.04 LTS
  # =====================================================
  config.vm.define "web-server" do |web|
    # Box configuration - ARM64 compatible Ubuntu
    web.vm.box = "bento/ubuntu-22.04"
    web.vm.box_version = "202508.03.0"
    web.vm.box_architecture = "arm64"
    
    # Network configuration
    web.vm.network "public_network", type: "dhcp"
    web.vm.network "private_network", ip: WEB_IP
    
    # Port forwarding
    web.vm.network "forwarded_port", guest: 80, host: 8080
    web.vm.network "forwarded_port", guest: 8000, host: 8000  # Laravel dev server
    web.vm.network "forwarded_port", guest: 22, host: 2200
    
    # Shared folders for Laravel development
    web.vm.synced_folder "./laravel-app", "/var/www/laravel", 
      create: true,
      owner: "www-data",
      group: "www-data",
      mount_options: ["dmode=775,fmode=664"]
    
    # Provider configuration
    web.vm.provider "virtualbox" do |vb|
      vb.name = "DevOps-Laravel-Server"
      vb.memory = "2048"  # Laravel needs more RAM
      vb.cpus = 2
      vb.gui = false
    end
    
    # Environment variables for provisioning
    web.vm.provision "shell" do |s|
      s.path = "scripts/provision-laravel-ubuntu.sh"
      s.env = {
        "LARAVEL_REPO" => LARAVEL_REPO,
        "DB_HOST" => DB_IP,
        "DB_PORT" => DB_PORT_GUEST,
        "DB_DATABASE" => "medcommerce_db",
        "DB_USERNAME" => "laravel_user", 
        "DB_PASSWORD" => "Laravel123!"
      }
    end
  end
  
  # =====================================================
  # DATABASE SERVER - CentOS 9 Stream  
  # =====================================================
  config.vm.define "db-server" do |db|
    # Box configuration
    db.vm.box = "bento/centos-stream-9"
    db.vm.box_version = "202508.03.0"
    db.vm.box_architecture = "arm64"
    db.vm.hostname = "mysql-db"
    
    # Network configuration
    db.vm.network "private_network", ip: DB_IP
    db.vm.network "forwarded_port", guest: DB_PORT_GUEST, host: DB_PORT_HOST
    db.vm.network "forwarded_port", guest: 22, host: 2201
    
    # Shared folders
    db.vm.synced_folder "./database", "/vagrant/database", create: true
    
    # Provider configuration
    db.vm.provider "virtualbox" do |vb|
      vb.name = "DevOps-MySQL-Server"
      vb.memory = "1024"
      vb.cpus = 1
      vb.gui = false
    end
    
    # Environment variables for provisioning
    db.vm.provision "shell" do |s|
      s.path = "scripts/provision-mysql-centos.sh"
      s.env = {
        "DB_ROOT_PASSWORD" => "RootPass123!",
        "LARAVEL_DB_NAME" => "laravel_db",
        "LARAVEL_DB_USER" => "laravel_user",
        "LARAVEL_DB_PASSWORD" => "Laravel123!",
        "WEB_SERVER_IP" => WEB_IP
      }
    end
  end
  
  # =====================================================
  # GLOBAL CONFIGURATION
  # =====================================================
  config.vm.box_check_update = true
  
  # SSH configuration
  config.ssh.insert_key = false
  config.ssh.forward_agent = true
  
  # Plugin configuration
  if Vagrant.has_plugin?("vagrant-vbguest")
    config.vbguest.auto_update = false
  end
  
end