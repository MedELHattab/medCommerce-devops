# Projet Laravel DevOps - Infrastructure Multi-Machines

## Description

Infrastructure DevOps avec Laravel utilisant VirtualBox et Vagrant. Ce projet déploie automatiquement une application Laravel complète avec base de données MySQL sur deux machines virtuelles distinctes.

## Architecture

```
┌─────────────────┐    Public Network    ┌─────────────────┐
│   DEVELOPER     │────────────────────▶ │   LARAVEL APP   │
│   localhost:8080│                      │   (Ubuntu)      │
└─────────────────┘                      └─────────┬───────┘
                                                   │
                                         Private Network
                                         (192.168.56.0/24)
                                                   │
                  Host Machine                     │
                  MySQL: localhost:3307           │
                        ▲                         │
                        └─────────────────────────┼───────┐
                                         ┌─────────▼───────┐
                                         │   MYSQL DB      │
                                         │   (CentOS)      │
                                         └─────────────────┘
```

## Stack Technique

### Web Server (Ubuntu 22.04)
- **PHP 8.2** avec extensions Laravel
- **Composer** pour la gestion des dépendances
- **Nginx** comme serveur web
- **Node.js 18** pour Laravel Mix/Vite
- **Laravel** clonée depuis GitHub

### Database Server (CentOS 9)
- **MySQL 8.0** optimisé pour Laravel
- **UTF8MB4** pour support Unicode complet
- **Backup automatique** (quotidien)
- **Monitoring** système

## Prérequis

- VirtualBox 7.1.0+ (ARM64 compatible)
- Vagrant 2.4.0+
- 4GB RAM minimum (2GB pour chaque VM)
- 15GB espace disque libre
- Git installé

## Installation Rapide

### 1. Cloner/Créer le projet

```bash
git clone https://github.com/votre-username/laravel-devops.git
# OU
mkdir laravel-devops && cd laravel-devops
```

### 2. Créer la structure

```bash
mkdir -p scripts database laravel-app
```

### 3. Copier les fichiers de configuration

- Vagrantfile (configuration principale)
- scripts/provision-laravel-ubuntu.sh
- scripts/provision-mysql-centos.sh

### 4. Configurer le repository Laravel

Dans le Vagrantfile, modifiez la variable `LARAVEL_REPO` :

```ruby
LARAVEL_REPO = "https://github.com/votre-username/laravel-project.git"
```

### 5. Lancer l'infrastructure

```bash
# Démarrer toute l'infrastructure
vagrant up

# Suivre les logs en détail
vagrant up --debug
```

## Configuration Laravel

### Repository GitHub

Vous pouvez utiliser n'importe quel repository Laravel :

```bash
# Repository Laravel de base
https://github.com/laravel/laravel.git

# Votre propre repository
https://github.com/votre-username/mon-projet-laravel.git

# Exemple de projet Laravel existant
https://github.com/LaravelDaily/Laravel-Roadmap-Learning-Path.git
```

### Variables d'Environnement

Le fichier `.env` est automatiquement configuré avec :

```env
APP_NAME=DevOpsLaravel
APP_ENV=production
DB_HOST=192.168.56.20
DB_PORT=3306
DB_DATABASE=laravel_db
DB_USERNAME=laravel_user
DB_PASSWORD=Laravel123!
```

## Accès aux Services

### Laravel Application
- **URL principale** : http://localhost:8080/
- **Serveur dev** : http://localhost:8000/ (manuel)
- **IP directe** : http://192.168.56.10/

### Base de Données

#### Depuis votre machine (host)
```bash
mysql -h localhost -P 3307 -u root -pRootPass123!
```

#### Depuis la VM web (pour Laravel)
```bash
mysql -h 192.168.56.20 -u laravel_user -pLaravel123! laravel_db
```

## Gestion des VMs

### Commandes de base

```bash
# Statut
vagrant status

# Connexion SSH
vagrant ssh web-server
vagrant ssh db-server

# Redémarrage
vagrant reload

# Arrêt
vagrant halt

# Destruction
vagrant destroy
```

### Commandes Laravel

```bash
# Se connecter au serveur web
vagrant ssh web-server

# Aller dans le dossier Laravel
cd /var/www/laravel

# Commandes Artisan
php artisan migrate
php artisan serve --host=0.0.0.0
php artisan tinker
```

## Développement

### Structure des Fichiers

```
laravel-devops/
├── Vagrantfile                 # Configuration Vagrant
├── README.md                   # Cette documentation  
├── scripts/
│   ├── provision-laravel-ubuntu.sh
│   └── provision-mysql-centos.sh
├── database/                   # Scripts SQL (auto-créés)
└── laravel-app/               # Code Laravel synchronisé
    └── (votre code Laravel)
```

### Synchronisation des Fichiers

Le dossier `laravel-app/` est synchronisé avec `/var/www/laravel/` dans la VM :

```bash
# Modifier des fichiers localement
echo "<?php echo 'Hello DevOps';" > laravel-app/test.php

# Vérifier dans la VM
vagrant ssh web-server -c "ls -la /var/www/laravel/"
```

### Workflow de Développement

1. **Modifier le code** dans `laravel-app/`
2. **Tester** via http://localhost:8080/
3. **Commiter** avec Git
4. **Déployer** sur d'autres environnements

## Base de Données

### Tables par Défaut

```sql
# Voir toutes les tables
SHOW TABLES;

# Voir les utilisateurs
SELECT * FROM users;

# Créer des données de test
INSERT INTO users (name, email, password) VALUES 
('Test User', 'test@example.com', '$2y$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi');
```

### Migrations Laravel

```bash
# Se connecter à la VM web
vagrant ssh web-server

# Aller dans Laravel
cd /var/www/laravel

# Exécuter les migrations
php artisan migrate

# Créer une nouvelle migration
php artisan make:migration create_products_table

# Rollback migrations
php artisan migrate:rollback
```

### Backup et Restauration

```bash
# Backup automatique (quotidien à 3h)
vagrant ssh db-server -c "sudo /usr/local/bin/laravel-backup.sh"

# Voir les backups
vagrant ssh db-server -c "ls -la /var/backups/mysql/laravel/"

# Restaurer un backup
vagrant ssh db-server
gunzip /var/backups/mysql/laravel/laravel_db_20231201_030001.sql.gz
mysql -u root -pRootPass123! laravel_db < /var/backups/mysql/laravel/laravel_db_20231201_030001.sql
```

## Monitoring et Logs

### Laravel Logs

```bash
# Logs Laravel
vagrant ssh web-server
sudo tail -f /var/www/laravel/storage/logs/laravel.log

# Logs Nginx
sudo tail -f /var/log/nginx/access.log
sudo tail -f /var/log/nginx/error.log

# Logs PHP-FPM
sudo tail -f /var/log/php8.2-fpm.log
```

### Base de Données

```bash
# Logs MySQL
vagrant ssh db-server
sudo tail -f /var/log/mysqld.log

# Monitoring custom
sudo tail -f /var/log/laravel-db-monitor.log

# Status MySQL
sudo systemctl status mysqld
```

### Monitoring Système

```bash
# CPU et RAM
vagrant ssh web-server -c "htop"

# Espace disque
vagrant ssh web-server -c "df -h"

# Processus PHP/Nginx
vagrant ssh web-server -c "ps aux | grep php"
```

## Troubleshooting

### Problèmes Courants

#### 1. Laravel n'affiche pas
```bash
# Vérifier Nginx
vagrant ssh web-server -c "sudo systemctl status nginx"

# Vérifier les permissions
vagrant ssh web-server -c "ls -la /var/www/laravel/"

# Tester localement
vagrant ssh web-server -c "curl -I http://localhost/"
```

#### 2. Erreur Base de Données
```bash
# Tester la connexion
vagrant ssh web-server
cd /var/www/laravel
php artisan tinker
>>> DB::connection()->getPdo();
```

#### 3. Composer/Dependencies
```bash
# Réinstaller les dépendances
vagrant ssh web-server
cd /var/www/laravel
sudo -u www-data composer install
```

#### 4. Permissions Laravel
```bash
# Réparer les permissions
vagrant ssh web-server
sudo chown -R www-data:www-data /var/www/laravel
sudo chmod -R 775 /var/www/laravel/storage
sudo chmod -R 775 /var/www/laravel/bootstrap/cache
```

### Logs de Debug

```bash
# Debug Vagrant
vagrant up --debug > debug.log 2>&1

# Debug Laravel
vagrant ssh web-server
cd /var/www/laravel
php artisan config:clear
php artisan cache:clear
php artisan route:clear
```

## Configuration Avancée

### Performance

```bash
# Optimiser Laravel pour production
vagrant ssh web-server
cd /var/www/laravel
php artisan config:cache
php artisan route:cache
php artisan view:cache
composer install --optimize-autoloader --no-dev
```

### Sécurité

```bash
# Changer les mots de passe par défaut
vagrant ssh db-server
mysql -u root -pRootPass123!
> ALTER USER 'root'@'localhost' IDENTIFIED BY 'nouveau-mot-de-passe';
> ALTER USER 'laravel_user'@'192.168.56.%' IDENTIFIED BY 'nouveau-mot-de-passe';
```

### SSL/HTTPS (optionnel)

```bash
# Générer certificat auto-signé
vagrant ssh web-server
sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout /etc/ssl/private/laravel.key \
  -out /etc/ssl/certs/laravel.crt
```

## Contribution

### Workflow Git

```bash
# Développement local
git checkout -b feature/nouvelle-fonctionnalité

# Modifier le code dans laravel-app/

# Tester dans les VMs
vagrant up
# Test sur http://localhost:8080/

# Commiter
git add .
git commit -m "Ajout nouvelle fonctionnalité"
git push origin feature/nouvelle-fonctionnalité
```

### Standards

- **PHP** : PSR-12
- **Laravel** : Conventions Laravel
- **Git** : Commits descriptifs
- **Documentation** : Markdown

## Ressources

### Documentation
- [Laravel Documentation](https://laravel.com/docs)
- [Vagrant Documentation](https://www.vagrantup.com/docs)
- [MySQL 8.0 Reference](https://dev.mysql.com/doc/refman/8.0/en/)

### Communauté
- [Laravel Community](https://laravel.com/community)
- [DevOps Subreddit](https://reddit.com/r/devops)
- [Stack Overflow Laravel](https://stackoverflow.com/questions/tagged/laravel)

---

**Projet réalisé dans le cadre de la formation DevOps - Simplon Maghreb**

**Auteur**: Votre Nom  
**Date**: $(date)  
**Version**: 1.0