#!/usr/bin/env bash
# SPOILER: sets up the fault. Runs as root inside the lab via stdin.
set -euo pipefail

mkdir -p /var/log/syncd /usr/local/libexec
# Pre-fill a little history so the file looks long-lived.
for i in $(seq 1 500); do echo "2026-12-01T00:00:00 sync ok batch=$i"; done > /var/log/syncd/activity.log

# Writer: keeps one descriptor open (so lsof/fuser can find it) and appends forever.
cat > /usr/local/libexec/rotate-helper <<'S'
#!/usr/bin/env bash
exec 3>>/var/log/syncd/activity.log
while :; do echo "$(date -Is) sync ok batch=$RANDOM" >&3; sleep 0.2; done
S
# Twist: a parent loop respawns the writer, so killing only the writer isn't enough.
cat > /usr/local/libexec/sync-agent <<'S'
#!/usr/bin/env bash
while :; do /usr/local/libexec/rotate-helper; sleep 1; done
S
chmod 755 /usr/local/libexec/rotate-helper /usr/local/libexec/sync-agent

# Detach from this exec session so it keeps running after break.sh returns.
setsid -f /usr/local/libexec/sync-agent </dev/null >/dev/null 2>&1
sleep 1
