#!/usr/bin/env bash
# SPOILER: install a writer whose reload hook signals its helper instead.
set -euo pipefail

mkdir -p /var/log/telemetry /run/telemetry /usr/local/libexec
cat > /usr/local/libexec/telemetry-helper <<'S'
#!/usr/bin/env bash
trap ':' HUP
while :; do sleep 1; done
S
cat > /usr/local/libexec/telemetry-writer <<'S'
#!/usr/bin/env bash
/usr/local/libexec/telemetry-helper &
echo "$!" > /run/telemetry/helper.pid
exec 3>>/var/log/telemetry/events.log
reopen() { exec 3>>/var/log/telemetry/events.log; }
probe() { [[ ! -f /run/telemetry/probe ]] || cat /run/telemetry/probe >&3; }
trap reopen HUP
trap probe USR1
while :; do
  printf '%s telemetry sample\n' "$(date -Is)" >&3
  sleep 0.3 & wait $! || :
done
S
cat > /usr/local/libexec/telemetry-reload <<'S'
#!/usr/bin/env bash
kill -HUP "$(cat /run/telemetry/helper.pid)"
S
chmod 755 /usr/local/libexec/telemetry-{helper,writer,reload}
cat > /etc/systemd/system/telemetry-writer.service <<'S'
[Unit]
Description=Telemetry event writer

[Service]
Type=simple
ExecStart=/usr/local/libexec/telemetry-writer
ExecReload=/usr/local/libexec/telemetry-reload
Restart=always

[Install]
WantedBy=multi-user.target
S
cat > /etc/logrotate.d/telemetry-writer <<'S'
/var/log/telemetry/events.log {
    daily
    rotate 1
    missingok
    notifempty
    create 0644 root root
    sharedscripts
    postrotate
        systemctl reload telemetry-writer.service
    endscript
}
S
systemctl daemon-reload
systemctl enable --now telemetry-writer.service
# Wait for the first record before seeding two rotations and a deleted open file.
for _ in {1..30}; do [[ -s /var/log/telemetry/events.log ]] && break; sleep 0.1; done
logrotate -f -s /run/telemetry/logrotate.status /etc/logrotate.d/telemetry-writer
# The writer still holds the first inode; make the new log eligible for rotation.
printf 'telemetry rotation initialized\n' >> /var/log/telemetry/events.log
logrotate -f -s /run/telemetry/logrotate.status /etc/logrotate.d/telemetry-writer
