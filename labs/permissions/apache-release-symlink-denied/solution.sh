#!/usr/bin/env bash
# SPOILER: point the public link at the live release and allow directory traversal.
set -euo pipefail
ln -sfn /srv/harbor/releases/2026-12-21 /srv/harbor/public/current
chmod 755 /srv/harbor/releases
systemctl restart apache2
