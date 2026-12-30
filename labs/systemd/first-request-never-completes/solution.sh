#!/usr/bin/env bash
# SPOILER: restore the descriptor contract and let the application use activation.
set -euo pipefail
sed -i 's/FileDescriptorName=archive-http/FileDescriptorName=report-http/' \
    /etc/systemd/system/meridian-report.socket.d/10-endpoint.conf
sed -i 's/REPORT_MODE=standalone/REPORT_MODE=auto/' /etc/default/meridian-report
# Socket first: a request still queued on it would start the service again.
systemctl stop meridian-report.socket
systemctl stop meridian-report.service
systemctl daemon-reload
systemctl start meridian-report.socket
