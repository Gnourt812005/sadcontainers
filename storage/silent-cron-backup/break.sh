#!/usr/bin/env bash
# SPOILER: sets up the fault. Runs as root inside the lab via stdin.
# The fault: the backup job runs as backupsvc, but its destination is owned by
# learner (the admin account), so root and learner both see it as writable
# while backupsvc cannot write there. The script hides tar's error, and the
# cron line hides the script's output too, so nothing reports the failure.
set -euo pipefail

# A system account for the job: no login, no home directory to tidy up.
id backupsvc >/dev/null 2>&1 || useradd --system --no-create-home --shell /usr/sbin/nologin backupsvc

# Application data the job archives. World-readable, as a normal install leaves it.
install -d -m 0755 /srv/app-data
cat > /srv/app-data/ledger-2026.csv <<'S'
date,account,amount
2026-12-01,ACME-01,120.50
2026-12-02,ACME-02,88.00
2026-12-03,ACME-01,14.25
S
cat > /srv/app-data/customers.csv <<'S'
id,name,region
1,Mirela,north
2,Tomas,south
S
printf 'retention_days=30\nformat=tar.gz\n' > /srv/app-data/settings.ini
chmod 0644 /srv/app-data/*

# Destination: owned by the admin account, so "ls -ld" looks fine to anyone checking as learner or root.
install -d -m 0755 /srv/backups
install -d -o learner -g learner -m 0755 /srv/backups/nightly

# The job's command. Its tar error goes to /dev/null, so a failed run is silent.
cat > /usr/local/bin/nightly-backup.sh <<'S'
#!/bin/sh
# Nightly archive of the application data, one dated file per run.
set -eu
src=/srv/app-data
dest=/srv/backups/nightly
out="$dest/backup-$(date +%Y%m%d-%H%M%S).tar.gz"
tar -czf "$out" -C "$src" . 2>/dev/null
S
chmod 0755 /usr/local/bin/nightly-backup.sh

# The crontab. MAILTO is empty, so cron sends no mail when a job fails.
# Second hidden error: 2>/dev/null on the job line itself.
cat > /etc/cron.d/nightly-backup <<'S'
# Nightly backup of the application data, run by the backup account.
SHELL=/bin/sh
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
MAILTO=""
30 2 * * * backupsvc /usr/local/bin/nightly-backup.sh 2>/dev/null
S
chmod 0644 /etc/cron.d/nightly-backup

# Start cron now so the lab is healthy at first glance (it is enabled in the image too).
systemctl enable --now cron.service >/dev/null 2>&1 || true
