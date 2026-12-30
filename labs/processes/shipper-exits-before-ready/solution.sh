#!/usr/bin/env bash
# SPOILER: allow the backlog's descriptors and provision writable checkpoint storage.
set -euo pipefail
install -d /etc/systemd/system/harbor-shipper.service.d
cat > /etc/systemd/system/harbor-shipper.service.d/resources.conf <<'UNIT'
[Service]
LimitNOFILE=512
UNIT
install -d -o harbor -g harbor -m 750 /var/lib/harbor-shipper/checkpoints
systemctl daemon-reload
systemctl restart harbor-shipper.service
