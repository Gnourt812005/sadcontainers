#!/usr/bin/env bash
# SPOILER: configure an inaccessible FPM socket and an incomplete path restriction.
set -euo pipefail

mkdir -p /srv/inventory/public /srv/inventory/data /srv/shared-templates /srv/private /run/php
cat > /srv/inventory/data/stock.csv <<'DATA'
Copper washers,120
Steel brackets,45
DATA
cat > /srv/shared-templates/header.php <<'PHP'
<h1>Parts inventory</h1>
PHP
cat > /srv/inventory/public/index.php <<'PHP'
<?php
require '/srv/shared-templates/header.php';
$rows = file('/srv/inventory/data/stock.csv', FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES);
if ($rows === false) { http_response_code(500); exit('Inventory unavailable'); }
foreach ($rows as $row) {
    [$name, $quantity] = explode(',', $row, 2);
    echo '<p>' . htmlspecialchars($name) . ': ' . htmlspecialchars($quantity) . '</p>';
}
PHP
# Ordinary filesystem permissions permit the probe; PHP's path policy must deny it.
echo 'internal planning data' > /srv/private/notes.txt
chmod 644 /srv/private/notes.txt

cat > /etc/php/8.4/fpm/pool.d/www.conf <<'CONF'
[www]
user = www-data
group = www-data
listen = /run/php/php8.4-fpm.sock
listen.owner = root
listen.group = root
listen.mode = 0660
pm = dynamic
pm.max_children = 5
pm.start_servers = 2
pm.min_spare_servers = 1
pm.max_spare_servers = 3
php_admin_value[open_basedir] = /srv/inventory
CONF
cat > /etc/apache2/ports.conf <<'CONF'
Listen 8431
CONF
cat > /etc/apache2/sites-available/inventory.conf <<'CONF'
<VirtualHost *:8431>
    ServerName localhost
    DocumentRoot /srv/inventory/public
    DirectoryIndex index.php
    ErrorLog ${APACHE_LOG_DIR}/inventory-error.log
    CustomLog ${APACHE_LOG_DIR}/inventory-access.log combined
    <Directory /srv/inventory/public>
        Require all granted
    </Directory>
    <FilesMatch "\.php$">
        SetHandler "proxy:unix:/run/php/php8.4-fpm.sock|fcgi://localhost/"
    </FilesMatch>
</VirtualHost>
CONF
a2dissite 000-default >/dev/null
a2enmod proxy proxy_fcgi >/dev/null
a2ensite inventory >/dev/null
systemctl enable php8.4-fpm apache2 >/dev/null
systemctl restart php8.4-fpm apache2
