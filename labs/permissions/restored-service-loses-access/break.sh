#!/usr/bin/env bash
# SPOILER: a restore loses metadata; the archive's numeric identities are foreign.
set -euo pipefail

for role in admin booking audit; do
  groupadd "museum-$role"
  useradd -M -g "museum-$role" -s /usr/sbin/nologin "museum-$role"
done
mkdir -p /srv/museum/{bookings,audit} /var/backups
printf 'id,seats\nB401,4\n' > /srv/museum/bookings/ledger.csv
printf 'day,total\n2026-11-17,4\n' > /srv/museum/audit/daily.csv
printf 'Museum booking desk\n' > /srv/museum/NOTICE
chown -R museum-admin:museum-admin /srv/museum
chown -R museum-booking:museum-booking /srv/museum/bookings
chown -R museum-audit:museum-audit /srv/museum/audit
chmod 755 /srv/museum
chmod 644 /srv/museum/NOTICE
chmod 2770 /srv/museum/bookings
chmod 660 /srv/museum/bookings/ledger.csv
chmod 750 /srv/museum/audit
chmod 640 /srv/museum/audit/daily.csv

# Preserve symbolic identities while representing a different host's IDs.
python3 - <<'PY'
import tarfile

def source_ids(info):
    ids = {"museum-admin": 23101, "museum-booking": 23102, "museum-audit": 23103}
    info.uid = ids[info.uname]
    info.gid = ids[info.gname]
    info.mtime = 1794873600
    return info

with tarfile.open('/var/backups/museum.tar', 'w', format=tarfile.USTAR_FORMAT) as archive:
    archive.add('/srv/museum', arcname='museum', filter=source_ids)
PY
sha256sum /var/backups/museum.tar > /var/backups/museum.tar.sha256
chmod 444 /var/backups/museum.tar /var/backups/museum.tar.sha256

# This represents the completed restore, followed by two front-desk bookings.
chown -R learner:learner /srv/museum
find /srv/museum -type d -exec chmod 700 {} +
find /srv/museum -type f -exec chmod 600 {} +
printf 'B402,3\nB403,2\n' >> /srv/museum/bookings/ledger.csv

cat > /etc/systemd/system/museum-booking.service <<'UNIT'
[Unit]
Description=Museum booking desk
After=network.target

[Service]
User=museum-booking
Group=museum-booking
ExecStart=/usr/bin/python3 /usr/local/lib/museum-booking.py
Restart=on-failure

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now museum-booking.service
for attempt in {1..12}; do
  if curl --noproxy '*' -fsS --max-time 0.2 http://127.0.0.1:8864/ >/dev/null 2>&1; then
    exit 0
  fi
  sleep 0.1
done
echo 'Booking desk failed to start.' >&2
exit 1
