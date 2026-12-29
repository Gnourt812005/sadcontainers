#!/usr/bin/env bash
# SPOILER: point the dashboard at the current upstream and exempt loopback from the proxy.
set -euo pipefail
cat > /etc/inventory-dashboard/environment <<'ENV'
INVENTORY_URL=http://127.0.0.1:8897/inventory
http_proxy=http://127.0.0.1:8898
no_proxy=localhost,127.0.0.1
ENV
systemctl restart inventory.service apache2.service
