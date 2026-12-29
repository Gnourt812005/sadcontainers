#!/usr/bin/env bash
# SPOILER: serve the issued chain and restore the service's release directory.
set -euo pipefail
cat /etc/docs/leaf.pem /etc/docs/intermediate.pem > /etc/docs/server.pem
rm -f /etc/systemd/system/docs-server.service.d/runtime.conf
systemctl daemon-reload
systemctl restart docs-server.service
