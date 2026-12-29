#!/usr/bin/env bash
# SPOILER: configure an outdated upstream and a proxy without a loopback exemption.
set -euo pipefail

mkdir -p /srv/inventory-dashboard /srv/inventory-service /srv/outbound-proxy /etc/inventory-dashboard /etc/systemd/system/apache2.service.d /var/lib/inventory-lab
cat > /srv/inventory-dashboard/index.php <<'PHP'
<!doctype html><html><body><h1>Inventory dashboard</h1>
<?php
$ch = curl_init(getenv('INVENTORY_URL'));
curl_setopt_array($ch, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 2, CURLOPT_FAILONERROR => true]);
$body = curl_exec($ch);
if ($body === false) {
    error_log('Inventory request failed: ' . curl_error($ch));
    echo '<p>Inventory data unavailable</p>';
} else {
    $data = json_decode($body, true);
    if (!is_array($data) || !isset($data['items'], $data['units'])) {
        error_log('Inventory response invalid');
        echo '<p>Inventory data unavailable</p>';
    } else {
        echo '<p>Items: ' . (int)$data['items'] . '</p><p>Units: ' . (int)$data['units'] . '</p>';
    }
}
curl_close($ch);
?>
</body></html>
PHP
cat > /srv/inventory-service/router.php <<'PHP'
<?php
if (parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH) !== '/inventory') {
    http_response_code(404);
    exit;
}
header('Content-Type: application/json');
readfile('/srv/inventory-service/inventory.json');
PHP
cat > /srv/inventory-service/inventory.json <<'JSON'
{"items": 17, "units": 284}
JSON
cat > /srv/outbound-proxy/router.php <<'PHP'
<?php
http_response_code(403);
header('Content-Type: text/plain');
echo "Outbound request denied\n";
PHP
cat > /etc/systemd/system/inventory.service <<'UNIT'
[Unit]
Description=Inventory HTTP service
After=network.target

[Service]
ExecStart=/usr/bin/php -S 127.0.0.1:8897 /srv/inventory-service/router.php
Restart=always

[Install]
WantedBy=multi-user.target
UNIT
cat > /etc/systemd/system/outbound-proxy.service <<'UNIT'
[Unit]
Description=Outbound HTTP policy proxy
After=network.target

[Service]
ExecStart=/usr/bin/php -S 127.0.0.1:8898 /srv/outbound-proxy/router.php
Restart=always

[Install]
WantedBy=multi-user.target
UNIT
cat > /etc/inventory-dashboard/environment <<'ENV'
INVENTORY_URL=http://127.0.0.1:8899/inventory
http_proxy=http://127.0.0.1:8898
no_proxy=localhost
ENV
cat > /etc/systemd/system/apache2.service.d/inventory.conf <<'UNIT'
[Service]
EnvironmentFile=/etc/inventory-dashboard/environment
UNIT
cat > /etc/apache2/ports.conf <<'APACHE'
Listen 8896
APACHE
cat > /etc/apache2/sites-available/000-default.conf <<'APACHE'
<VirtualHost *:8896>
    DocumentRoot /srv/inventory-dashboard
    <Directory /srv/inventory-dashboard>
        Require all granted
    </Directory>
    ErrorLog ${APACHE_LOG_DIR}/inventory-error.log
    CustomLog ${APACHE_LOG_DIR}/inventory-access.log combined
</VirtualHost>
APACHE
# Preserve a baseline outside the protected paths for later comparison.
(cd / && find etc/apache2 srv/inventory-dashboard -type f -print0 | sort -z | xargs -0 sha256sum; find etc/apache2 srv/inventory-dashboard -type l -printf '%p -> %l\n' | sort) > /var/lib/inventory-lab/files.sha256
systemctl daemon-reload
systemctl enable --now inventory.service outbound-proxy.service
systemctl restart apache2.service
