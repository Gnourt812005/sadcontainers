#!/usr/bin/env bash
# SPOILER: correct both PID-file sources while retaining the maintenance deadlines.
set -euo pipefail
systemctl stop parcel-cleanup-current.timer parcel-cleanup-archive.timer \
  parcel-cleanup-current.service parcel-cleanup-archive.service
rm -f /etc/systemd/system/parcel-cleanup-current.service.d/20-compat.conf
sed -i 's|CLEANUP_PIDFILE=/run/parcel/export.pid|CLEANUP_PIDFILE=/run/parcel/maintenance/archive.pid|' \
  /usr/local/libexec/parcel-cleanup-legacy
systemctl daemon-reload
systemctl reset-failed
systemctl start parcel-cleanup-current.timer parcel-cleanup-archive.timer
