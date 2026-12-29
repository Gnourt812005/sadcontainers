#!/usr/bin/env bash
# SPOILER: sets up the fault. Runs as root inside the lab via stdin.
set -euo pipefail

mkdir -p /var/log/healthd /usr/local/libexec /usr/local/sbin
# Older history, so the log looks like it was healthy until recently.
for i in $(seq 1 20); do echo "2026-12-01T00:00:0$((i % 10)) OK"; done > /var/log/healthd/status.log

# A tiny HTTP responder on 8080, started by socket activation (systemd listens,
# starts one instance per connection, and hands it the socket on stdin/stdout).
cat > /usr/local/libexec/healthz-respond <<'S'
#!/usr/bin/env bash
read -r -t 2 _ || true
printf 'HTTP/1.0 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 3\r\n\r\nOK\n'
S
chmod 755 /usr/local/libexec/healthz-respond
cat > /etc/systemd/system/healthz.socket <<'S'
[Unit]
Description=Health endpoint socket

[Socket]
ListenStream=127.0.0.1:8080
Accept=yes

[Install]
WantedBy=sockets.target
S
cat > /etc/systemd/system/healthz@.service <<'S'
[Unit]
Description=Health endpoint request

[Service]
ExecStart=/usr/local/libexec/healthz-respond
StandardInput=socket
StandardOutput=socket
S

# The health check. Twist: it probes port 8081, where nothing listens, so it
# writes FAIL lines (not OK lines) even when the service is perfectly fine.
cat > /usr/local/sbin/healthd-check <<'S'
#!/usr/bin/env bash
log=/var/log/healthd/status.log
ts=$(date -Is)
if curl -fsS --max-time 2 http://127.0.0.1:8081/healthz >/dev/null 2>&1; then
  echo "$ts OK" >> "$log"
else
  echo "$ts FAIL probe=8081" >> "$log"
fi
S
chmod 755 /usr/local/sbin/healthd-check

cat > /etc/systemd/system/healthd.service <<'S'
[Unit]
Description=Run the health probe once

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/healthd-check
S

# Twist: the timer is enabled, but its Unit= is misspelled. The misspelled unit
# exists (a stale leftover that does nothing), so the timer starts fine and
# every trigger runs the wrong thing. AccuracySec keeps it snappy.
cat > /etc/systemd/system/healthd-chek.service <<'S'
[Unit]
Description=Old health probe (stale leftover)

[Service]
Type=oneshot
ExecStart=/bin/true
S
cat > /etc/systemd/system/healthd.timer <<'S'
[Unit]
Description=Health probe every 2 seconds

[Timer]
OnBootSec=1s
OnUnitActiveSec=2s
AccuracySec=100ms
Unit=healthd-chek.service

[Install]
WantedBy=timers.target
S

systemctl daemon-reload
systemctl enable --now healthz.socket
systemctl enable healthd.timer
systemctl start healthd.timer
