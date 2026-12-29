#!/usr/bin/env bash
# SPOILER: sets up the fault. Runs as root inside the lab via stdin.
set -euo pipefail

# The wiki's files. Its page carries a marker the check looks for.
mkdir -p /srv/team-wiki /var/www/placeholder
cat > /srv/team-wiki/index.html <<'H'
<!doctype html>
<title>Team wiki</title>
<h1>Team wiki: deploy runbook index</h1>
H

# The wiki's server block, written to sites-available but never enabled.
# No server_name and no default_server: it only answers once it is the default for port 80.
cat > /etc/nginx/sites-available/team-wiki <<'C'
server {
    listen 80;
    root /srv/team-wiki;
    index index.html;
    # Marks responses from this block, so the check can tell it apart from other sites.
    add_header X-Served-By team-wiki always;
    location / {
        try_files $uri $uri/ =404;
    }
}
C

# The default site is enabled, but its root is an empty placeholder directory.
# Enabling the wiki alone is not enough: this default_server still wins for localhost.
cat > /etc/nginx/sites-available/default <<'C'
server {
    listen 80 default_server;
    root /var/www/placeholder;
    index index.html;
    location / {
        try_files $uri $uri/index.html =404;
    }
}
C
rm -f /etc/nginx/sites-enabled/*
ln -s /etc/nginx/sites-available/default /etc/nginx/sites-enabled/default

systemctl enable nginx >/dev/null 2>&1 || true
nginx -t >/dev/null 2>&1
systemctl restart nginx
