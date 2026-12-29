#!/usr/bin/env bash
# SPOILER: deploys a site with an obsolete index and a shadowed redirect.
set -euo pipefail

mkdir -p /srv/docs-site/service-health /srv/docs-site/archive /var/lib/docs-release
cat > /srv/docs-site/welcome.html <<'PAGE'
<!doctype html>
<title>Field Notes</title>
<h1>Field Notes documentation</h1>
<p>Release 2026.12</p>
PAGE
cat > /srv/docs-site/service-health/index.html <<'PAGE'
<!doctype html>
<title>Service health</title>
<h1>All documentation services operational</h1>
PAGE
cat > /srv/docs-site/archive/index.html <<'PAGE'
<!doctype html>
<title>Archived links</title>
<h1>Archived documentation links</h1>
PAGE
(cd /srv/docs-site && sha256sum welcome.html > /var/lib/docs-release/manifest.sha256)
cat > /etc/apache2/ports.conf <<'CONF'
Listen 8937
CONF
cat > /etc/apache2/sites-available/docs.conf <<'CONF'
<VirtualHost *:8937>
    ServerName localhost
    DocumentRoot /srv/docs-site
    <Directory /srv/docs-site>
        Options -Indexes +FollowSymLinks
        AllowOverride None
        Require all granted
        DirectoryIndex landing.html
    </Directory>
    <Directory /srv/docs-site/service-health>
        DirectoryIndex index.html
    </Directory>
    RedirectMatch 302 ^/previous(.*)$ /archive$1
    Redirect 302 /previous-health /service-health/
</VirtualHost>
CONF
a2dissite 000-default >/dev/null
a2ensite docs >/dev/null
apache2ctl -t
systemctl enable --now apache2 >/dev/null
