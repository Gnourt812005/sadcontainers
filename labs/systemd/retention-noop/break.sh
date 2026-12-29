#!/usr/bin/env bash
# SPOILER: sets up the fault. Runs as root inside the lab via stdin.
set -euo pipefail

mkdir -p /srv/reports/outbox /srv/reports/archive /usr/local/sbin
# Old reports (30 days) and one fresh report. touch -d sets the mtime (the
# file's age) but leaves ctime at "now", which is what the script wrongly tests.
for i in 1 2 3; do
  f=/srv/reports/outbox/report-old-$i.csv
  echo "id,total" > "$f"; touch -d '30 days ago' "$f"
done
echo "id,total" > /srv/reports/outbox/report-new-1.csv
echo "id,total" > /srv/reports/archive/report-2025-11.csv
touch -d '60 days ago' /srv/reports/archive/report-2025-11.csv

# The cleanup script. Its directory and window are sensible defaults; the
# age test is the bug (ctime, not mtime).
cat > /usr/local/sbin/prune-outbox <<'S'
#!/usr/bin/env bash
# Delete files in the outbox that are older than the retention window.
set -euo pipefail
dir=${OUTBOX_DIR:-/srv/reports/outbox}
days=${RETENTION_DAYS:-10}
find "$dir" -maxdepth 1 -type f -ctime +"$days" -delete
S
chmod 755 /usr/local/sbin/prune-outbox

cat > /etc/systemd/system/prune-outbox.service <<'S'
[Unit]
Description=Prune old report files from the outbox

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/prune-outbox
S

# A leftover drop-in from an earlier move: it points the job at the archive
# instead of the outbox. systemd applies it on top of the unit file.
mkdir -p /etc/systemd/system/prune-outbox.service.d
cat > /etc/systemd/system/prune-outbox.service.d/local.conf <<'S'
[Service]
Environment=OUTBOX_DIR=/srv/reports/archive
S

systemctl daemon-reload
