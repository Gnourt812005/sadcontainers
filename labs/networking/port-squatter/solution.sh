#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
set -euo pipefail

# Don't kill the status page: systemd would just restart it on the same port.
# Move it to a free port in its own config instead, then free 8080 for the ledger.
sed -i 's/^STATUS_PORT=8080$/STATUS_PORT=8081/' /etc/status-page/status-page.env
systemctl restart status-page
systemctl start ledger-api
