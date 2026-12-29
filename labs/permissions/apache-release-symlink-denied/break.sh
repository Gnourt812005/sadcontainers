#!/usr/bin/env bash
# SPOILER: deploy a stale release link and deny traversal to the current release.
set -euo pipefail

mkdir -p /srv/harbor/releases/2026-12-21/private /srv/harbor/public
cat > /srv/harbor/releases/2026-12-21/index.html <<'PAGE'
<!doctype html>
<html lang="en">
<head><meta charset="utf-8"><title>Harbor portal</title><link rel="stylesheet" href="/style.css"></head>
<body><main><h1>Harbor portal</h1><p>Release service is ready.</p></main></body>
</html>
PAGE
cat > /srv/harbor/releases/2026-12-21/style.css <<'CSS'
body { font-family: sans-serif; background: #eef4f5; color: #163d46; }
main { max-width: 40rem; margin: 4rem auto; }
CSS
cat > /srv/harbor/releases/2026-12-21/private/deployment.env <<'PRIVATE'
DEPLOYMENT_CHANNEL=internal
PRIVATE
chmod 755 /srv/harbor /srv/harbor/public /srv/harbor/releases/2026-12-21
chmod 700 /srv/harbor/releases /srv/harbor/releases/2026-12-21/private
chmod 644 /srv/harbor/releases/2026-12-21/index.html /srv/harbor/releases/2026-12-21/style.css
chmod 600 /srv/harbor/releases/2026-12-21/private/deployment.env
ln -s /srv/harbor/releases/2026-11-01 /srv/harbor/public/current
(cd /srv/harbor/releases/2026-12-21 && sha256sum index.html style.css) > /srv/harbor/manifest.sha256

cat > /etc/apache2/ports.conf <<'CONF'
Listen 8647
CONF
cat > /etc/apache2/sites-available/harbor.conf <<'CONF'
<VirtualHost *:8647>
    ServerName localhost
    DocumentRoot /srv/harbor/public/current
    <Directory /srv/harbor/public/current>
        Options FollowSymLinks
        AllowOverride None
        Require all granted
    </Directory>
    ErrorLog ${APACHE_LOG_DIR}/harbor-error.log
    CustomLog ${APACHE_LOG_DIR}/harbor-access.log combined
</VirtualHost>
CONF
a2dissite 000-default >/dev/null
a2ensite harbor >/dev/null
# Record the configuration and release manifest outside the deployment tree.
{ find /etc/apache2 -printf '%y %p %l\n' | sort; find /etc/apache2 -type f -print0 | sort -z | xargs -0 sha256sum; } > /root/harbor-apache.sha256
sha256sum /srv/harbor/manifest.sha256 > /root/harbor-manifest.sha256
systemctl enable apache2 >/dev/null
systemctl restart apache2
