#!/usr/bin/env bash
# SPOILER: restore the packaged startup command and allow traversal to the site.
set -euo pipefail
rm -f /etc/systemd/system/nginx.service.d/release.conf
systemctl daemon-reload
chmod 755 /srv/helpdesk
systemctl restart nginx
