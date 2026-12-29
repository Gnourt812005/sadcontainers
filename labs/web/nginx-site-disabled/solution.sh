#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
set -euo pipefail
# Only one site may claim port 80 as the default: swap the placeholder for the wiki.
rm -f /etc/nginx/sites-enabled/default
ln -s /etc/nginx/sites-available/team-wiki /etc/nginx/sites-enabled/team-wiki
nginx -t
systemctl reload nginx
