#!/usr/bin/env bash
# SPOILER: align the upstream with Gunicorn and grant its group directory traversal.
set -euo pipefail
sed -i 's@/run/shipment-api/api.sock@/run/shipment/api.sock@' /etc/nginx/sites-available/shipment
mkdir -p /etc/systemd/system/shipment-api.service.d
cat > /etc/systemd/system/shipment-api.service.d/runtime.conf <<'UNIT'
[Service]
RuntimeDirectoryMode=0750
UNIT
systemctl daemon-reload
systemctl restart shipment-api.service nginx.service
