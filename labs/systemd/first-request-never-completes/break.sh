#!/usr/bin/env bash
# SPOILER: a renamed activation descriptor and standalone mode independently bypass the socket.
set -euo pipefail

mkdir -p /etc/systemd/system/meridian-report.socket.d
cat > /etc/systemd/system/meridian-report.socket <<'UNIT'
[Unit]
Description=Meridian report endpoint

[Socket]
ListenStream=127.0.0.1:8891
FileDescriptorName=report-http
Service=meridian-report.service

[Install]
WantedBy=sockets.target
UNIT
cat > /etc/systemd/system/meridian-report.socket.d/10-endpoint.conf <<'UNIT'
[Socket]
FileDescriptorName=archive-http
UNIT
cat > /etc/systemd/system/meridian-report.service <<'UNIT'
[Unit]
Description=Meridian report service

[Service]
Type=simple
EnvironmentFile=/etc/default/meridian-report
ExecStart=/usr/bin/python3 -u /usr/local/libexec/meridian-report.py
TimeoutStopSec=1
UNIT
cat > /etc/default/meridian-report <<'ENV'
REPORT_MODE=standalone
ENV
systemctl daemon-reload
systemctl enable --now meridian-report.socket
