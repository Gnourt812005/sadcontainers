#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
# Two faults: the URL points at the wrong port, and the job's environment sends
# the request through the caching proxy, which answers with a stale copy.
set -euo pipefail

sed -i 's#^URL=.*#URL=http://127.0.0.1:8080/status.txt#' /usr/local/libexec/status-snapshot
rm -f /etc/systemd/system/status-snapshot.service.d/proxy.conf
rmdir /etc/systemd/system/status-snapshot.service.d 2>/dev/null || true
systemctl daemon-reload
systemctl start status-snapshot.service
