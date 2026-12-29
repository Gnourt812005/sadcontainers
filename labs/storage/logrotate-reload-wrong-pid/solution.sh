#!/usr/bin/env bash
# SPOILER: reload the writer itself and release its old log descriptor.
set -euo pipefail
sed -i 's|^ExecReload=.*|ExecReload=/bin/kill -HUP $MAINPID|' /etc/systemd/system/telemetry-writer.service
systemctl daemon-reload
systemctl reload telemetry-writer.service
