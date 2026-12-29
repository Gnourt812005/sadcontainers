#!/usr/bin/env bash
# SPOILER: sets up the fault. Runs as root inside the lab via stdin.
set -euo pipefail

mkdir -p /run/beacon /var/lib/beacon /usr/local/libexec
mkfifo -m 0600 /run/beacon/pipe.fifo
: > /var/lib/beacon/received.log

# Producer (the fault): a fresh open/write/close for every message. Between
# messages the pipe has no writer, so the reader sees EOF and gives up.
# The $(date) fork makes that gap real: without it the reader might never see EOF.
cat > /usr/local/libexec/beacon-feed <<'S'
#!/usr/bin/env bash
# Publish one numbered message per loop to the pipe that beacon-sink reads.
FIFO=/run/beacon/pipe.fifo
seq=0
while :; do
  seq=$((seq + 1))
  echo "seq=$seq $(date -Is)" > "$FIFO"
done
S

# Consumer: reads until the pipe closes, then exits; systemd restarts it.
cat > /usr/local/libexec/beacon-sink <<'S'
#!/usr/bin/env bash
# Read messages from the pipe and append them to the received log.
while IFS= read -r line; do
  printf '%s\n' "$line" >> /var/lib/beacon/received.log
done < /run/beacon/pipe.fifo
S
chmod 755 /usr/local/libexec/beacon-feed /usr/local/libexec/beacon-sink

cat > /etc/systemd/system/beacon-feed.service <<'U'
[Unit]
Description=Beacon feed (publishes numbered messages)

[Service]
ExecStart=/usr/local/libexec/beacon-feed
Restart=always

[Install]
WantedBy=multi-user.target
U

cat > /etc/systemd/system/beacon-sink.service <<'U'
[Unit]
Description=Beacon sink (writes received messages to a log)
# Never give up restarting: the sink is expected to come back whenever the feed does.
StartLimitIntervalSec=0

[Service]
ExecStart=/usr/local/libexec/beacon-sink
Restart=always
RestartSec=1

[Install]
WantedBy=multi-user.target
U

systemctl daemon-reload
systemctl enable --now beacon-sink.service beacon-feed.service
