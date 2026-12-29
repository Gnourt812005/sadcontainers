#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
set -euo pipefail

# Open the pipe for writing once and keep that descriptor for the whole run.
# The reader then never sees EOF, so it never has to be restarted, and the
# writer no longer pays for a reopen on every message.
cat > /usr/local/libexec/beacon-feed <<'S'
#!/usr/bin/env bash
# Publish one numbered message per loop to the pipe that beacon-sink reads.
FIFO=/run/beacon/pipe.fifo
exec 3> "$FIFO"
seq=0
while :; do
  seq=$((seq + 1))
  echo "seq=$seq $(date -Is)" >&3
done
S
chmod 755 /usr/local/libexec/beacon-feed
systemctl restart beacon-feed.service
