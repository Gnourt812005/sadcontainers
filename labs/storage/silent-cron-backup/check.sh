#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
# Instead of waiting for the 02:30 schedule, run the job's exact command line,
# as the user the crontab names, then look for a fresh archive made by it.
set -uo pipefail

cronfile=/etc/cron.d/nightly-backup
dest=/srv/backups/nightly
src=/srv/app-data

[[ -f $cronfile ]] || { echo "the crontab $cronfile is missing"; exit 1; }

# The job line: skip comments, blank lines and VAR=value lines.
job=$(grep -vE '^[[:space:]]*(#|$)|^[A-Za-z_]+=' "$cronfile" | head -n1)
[[ -n $job ]] || { echo "no job line in $cronfile"; exit 1; }
read -r _min _hour _dom _mon _dow user cmd <<<"$job"

# The job must keep running as its own account, not as root.
[[ $user == backupsvc ]] || { echo "the job is set to run as '$user', not backupsvc"; exit 1; }

# A world-writable destination is not a fix (anyone could plant files in it).
perm=$(stat -c %a "$dest" 2>/dev/null) || { echo "$dest does not exist"; exit 1; }
(( (8#$perm & 2) == 0 )) || { echo "$dest is world-writable ($perm)"; exit 1; }

# Run the job the way cron would: clean environment, the crontab's PATH, the user's HOME.
path=$(sed -n 's/^PATH=//p' "$cronfile" | tail -n1)
home=$(getent passwd "$user" | cut -d: -f6)
runuser=$(command -v runuser)

marker=$(mktemp)
trap 'rm -f "$marker"' EXIT
sleep 1   # so the archive's mtime is clearly newer than the marker
env -i HOME="$home" LOGNAME="$user" USER="$user" SHELL=/bin/sh PATH="$path" \
  "$runuser" -u "$user" -- /bin/sh -c "$cmd"
rc=$?
(( rc == 0 )) || { echo "the job's command exited with status $rc when run as $user"; exit 1; }

new=$(find "$dest" -maxdepth 1 -name 'backup-*.tar.gz' -newer "$marker" | head -n1)
[[ -n $new ]] || { echo "the job ran as $user but no new archive appeared in $dest"; exit 1; }

# The archive must hold the real application data, so a hand-made file does not count.
tar -xzOf "$new" ./ledger-2026.csv 2>/dev/null | cmp -s - "$src/ledger-2026.csv" \
  || { echo "the new archive in $dest does not hold the application data"; exit 1; }
