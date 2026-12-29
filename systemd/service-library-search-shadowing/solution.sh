#!/usr/bin/env bash
# SPOILER: select the approved library in both the service environment and worker configuration.
set -euo pipefail
for app in front worker; do
  cat > "/etc/systemd/system/badge-$app.service.d/library.conf" <<'UNIT'
[Service]
Environment="LD_LIBRARY_PATH=/opt/badge/approved"
UNIT
done
printf '%s\n' '/opt/badge/approved/libbadge.so' > /etc/badge/worker.conf
systemctl daemon-reload
systemctl restart badge-front.service badge-worker.service
