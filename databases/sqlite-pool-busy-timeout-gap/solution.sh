#!/usr/bin/env bash
# SPOILER: configure each connection and release the write lock before the report refresh.
set -euo pipefail
sed -i 's|/var/lib/reservations/bookings.db?_busy_timeout=0"|/var/lib/reservations/bookings.db?_busy_timeout=5000"|' /opt/reservations/main.go
sed -i '/    \/\/ Refresh the report counter/i\    if err = tx.Commit(); err != nil { http.Error(w, err.Error(), 503); return }' /opt/reservations/main.go
# Remove only the later commit in report, retaining the reservation commit.
sed -i '/    if resp.StatusCode != http.StatusOK/{n; /    if err = tx.Commit();/d;}' /opt/reservations/main.go
/opt/reservations/build
systemctl restart reservations.service
