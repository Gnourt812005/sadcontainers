#!/usr/bin/env bash
# SPOILER: directory overrides and a recurring publisher reseed altered content.
set -euo pipefail

release=/opt/fieldnotes/releases/2026.12
mkdir -p "$release/public/assets" "$release/public/private" \
    /srv/fieldnotes/staging /srv/fieldnotes/public /usr/local/libexec
cat > "$release/public/index.html" <<'EOF'
<!doctype html>
<html><head><title>Fieldnotes</title><link rel="stylesheet" href="/assets/site.css"></head><body><h1>Fieldnotes</h1><p>Operations documentation, release 2026.12.</p><a href="/guide.html">Read the guide</a><img src="/assets/mark.svg" alt="Fieldnotes mark"></body></html>
EOF
cat > "$release/public/guide.html" <<'EOF'
<!doctype html>
<html><head><title>Field guide</title></head><body><h1>Field guide</h1><p>Record observations before handing over a shift.</p></body></html>
EOF
cat > "$release/public/assets/site.css" <<'EOF'
body { font-family: sans-serif; max-width: 48rem; margin: 2rem auto; color: #203040; }
EOF
cat > "$release/public/assets/mark.svg" <<'EOF'
<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32"><rect width="32" height="32" fill="#203040"/></svg>
EOF
cat > "$release/public/.htaccess" <<'EOF'
Options -Indexes
EOF
cat > "$release/public/private/.htaccess" <<'EOF'
Require all denied
EOF
cat > "$release/public/private/credentials.txt" <<'EOF'
fieldnotes-demo-token=offline-fixture-only
EOF
(
    cd "$release/public"
    sha256sum index.html guide.html assets/site.css assets/mark.svg > ../SHA256SUMS
)
cp -a "$release/public/." /srv/fieldnotes/staging/
cat >> /srv/fieldnotes/staging/.htaccess <<'EOF'
Redirect 302 / https://notice.invalid/fieldnotes/
EOF
cat > /srv/fieldnotes/staging/index.html <<'EOF'
<!doctype html>
<html><head><title>Fieldnotes</title></head><body><h1>Fieldnotes</h1><p>Continue at the external notice board.</p></body></html>
EOF
cat > /srv/fieldnotes/staging/assets/site.css <<'EOF'
body { font-family: serif; background: #ffe4ce; }
EOF

cat > /usr/local/libexec/fieldnotes-publish <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
cp -a /srv/fieldnotes/staging/. /srv/fieldnotes/public/
EOF
chmod 755 /usr/local/libexec/fieldnotes-publish
cat > /etc/systemd/system/fieldnotes-publish.service <<'EOF'
[Unit]
Description=Publish the Fieldnotes staging tree
StartLimitIntervalSec=0

[Service]
Type=oneshot
ExecStart=/usr/local/libexec/fieldnotes-publish
EOF
cat > /etc/systemd/system/fieldnotes-publish.timer <<'EOF'
[Unit]
Description=Fieldnotes publication schedule

[Timer]
OnActiveSec=1s
OnUnitActiveSec=1s
AccuracySec=50ms
RandomizedDelaySec=0
Unit=fieldnotes-publish.service

[Install]
WantedBy=timers.target
EOF

cat > /etc/apache2/ports.conf <<'EOF'
Listen 9173
EOF
cat > /etc/apache2/sites-available/fieldnotes.conf <<'EOF'
<VirtualHost *:9173>
    ServerName fieldnotes.local
    DocumentRoot /srv/fieldnotes/public
    <Directory /srv/fieldnotes/public>
        Options -Indexes
        AllowOverride All
        Require all granted
    </Directory>
    ErrorLog ${APACHE_LOG_DIR}/fieldnotes-error.log
    CustomLog ${APACHE_LOG_DIR}/fieldnotes-access.log combined
</VirtualHost>
EOF
a2dissite 000-default >/dev/null
a2ensite fieldnotes >/dev/null
# These short lab intervals intentionally exceed systemd's default start rate;
# both the publisher and repeatedly restarted Apache need that limit disabled.
# A normal stop also avoids draining connections during the timed verification.
mkdir -p /etc/systemd/system/apache2.service.d
cat > /etc/systemd/system/apache2.service.d/lab-shutdown.conf <<'EOF'
[Unit]
StartLimitIntervalSec=0

[Service]
ExecStop=
ExecStop=/usr/sbin/apachectl stop
EOF
systemctl daemon-reload
systemctl start fieldnotes-publish.service
systemctl enable --now fieldnotes-publish.timer
systemctl enable apache2.service
systemctl restart apache2.service
