#!/usr/bin/env bash
# SPOILER: two maintenance launchers share the exporter's PID-file target.
set -euo pipefail
mkdir -p /usr/local/libexec /etc/parcel /etc/systemd/system/parcel-cleanup-current.service.d \
  /var/lib/parcel/input /var/lib/parcel/exports /var/log/parcel /run/parcel/maintenance
cat > /etc/tmpfiles.d/parcel.conf <<'S'
d /run/parcel 0755 root root -
d /run/parcel/maintenance 0755 root root -
S
cat > /usr/local/libexec/parcel-export <<'S'
#!/usr/bin/python3
import hashlib
import os
from pathlib import Path
import sys
import time

batch = sys.argv[1]
if not batch.replace('-', '').replace('_', '').isalnum():
    sys.exit('invalid batch name')
source = Path('/var/lib/parcel/input')
target = Path('/var/lib/parcel/exports') / batch
target.mkdir(exist_ok=True)
Path('/run/parcel/export.pid').write_text(str(os.getpid()) + '\n')
for entry in (source / 'manifest.sha256').read_text().splitlines():
    digest, name = entry.split()
    data = (source / name).read_bytes()
    if hashlib.sha256(data).hexdigest() != digest:
        sys.exit('input checksum mismatch')
    with (target / name).open('wb') as output:
        for offset in range(0, len(data), 1024):
            output.write(data[offset:offset + 1024])
            output.flush()
            time.sleep(0.075)
(target / 'complete').write_text(batch + '\n')
S
cat > /usr/local/libexec/parcel-worker <<'S'
#!/usr/bin/python3
import os
from pathlib import Path
import sys
import time

if sys.argv[1] == 'stall':
    lane, request = sys.argv[2:4]
    with (Path('/var/log/parcel') / (lane + '.log')).open('a') as log:
        log.write(f'stalled request={request} pid={os.getpid()}\n')
    while True:
        time.sleep(60)
else:
    time.sleep(0.05)
S
cat > /usr/local/libexec/parcel-cleanup <<'S'
#!/usr/bin/env bash
set -eu
lane=$1
mkdir -p /run/parcel/maintenance
mode=normal
request=scheduled
if [[ -s /run/parcel/maintenance/$lane.stall ]]; then
    mode=stall
    read -r request < /run/parcel/maintenance/$lane.stall
fi
/usr/local/libexec/parcel-worker "$mode" "$lane" "$request" &
worker=$!
printf '%s\n' "$worker" > "/run/parcel/maintenance/$lane.pid"
printf 'started request=%s pid=%s\n' "$request" "$worker" >> "/var/log/parcel/$lane.log"
sleep "$CLEANUP_DEADLINE"
if [[ -s $CLEANUP_PIDFILE ]]; then
    read -r target < "$CLEANUP_PIDFILE"
    if [[ $target =~ ^[0-9]+$ ]] && (( target > 1 )); then
        kill -TERM "$target" 2>/dev/null || true
    fi
fi
status=0
wait "$worker" || status=$?
printf 'finished request=%s pid=%s status=%s\n' "$request" "$worker" "$status" >> "/var/log/parcel/$lane.log"
S
cat > /usr/local/libexec/parcel-cleanup-legacy <<'S'
#!/usr/bin/env bash
export CLEANUP_PIDFILE=/run/parcel/export.pid
exec /usr/local/libexec/parcel-cleanup archive
S
chmod 755 /usr/local/libexec/parcel-{export,worker,cleanup,cleanup-legacy}
/usr/bin/python3 - <<'PY'
import hashlib
from pathlib import Path
root = Path('/var/lib/parcel/input')
manifest = []
for i in range(4):
    name = f'part-{i}.dat'
    data = bytes((i * 37 + j) % 256 for j in range(4096))
    (root / name).write_bytes(data)
    manifest.append(f'{hashlib.sha256(data).hexdigest()}  {name}\n')
(root / 'manifest.sha256').write_text(''.join(manifest))
PY
cat > /etc/parcel/current.env <<'S'
CLEANUP_PIDFILE=/run/parcel/maintenance/current.pid
CLEANUP_DEADLINE=0.30
S
cat > /etc/parcel/archive.env <<'S'
CLEANUP_PIDFILE=/run/parcel/maintenance/archive.pid
CLEANUP_DEADLINE=0.30
S
cat > /etc/parcel/compat.env <<'S'
CLEANUP_PIDFILE=/run/parcel/export.pid
S
cat > /etc/systemd/system/parcel-export@.service <<'S'
[Unit]
Description=Parcel batch export %i
After=systemd-tmpfiles-setup.service
[Service]
Type=oneshot
ExecStart=/usr/local/libexec/parcel-export %i
TimeoutStartSec=10
S
for lane in current archive; do
    launcher="/usr/local/libexec/parcel-cleanup $lane"
    if [[ $lane == archive ]]; then launcher=/usr/local/libexec/parcel-cleanup-legacy; fi
    # These subsecond fixtures exceed systemd's default five starts per ten
    # seconds. Keep the deliberate schedule from exhausting the start budget.
    cat > "/etc/systemd/system/parcel-cleanup-$lane.service" <<S
[Unit]
Description=Parcel $lane maintenance
After=systemd-tmpfiles-setup.service
StartLimitIntervalSec=0
[Service]
Type=oneshot
EnvironmentFile=/etc/parcel/$lane.env
ExecStart=$launcher
TimeoutStartSec=2
S
    cat > "/etc/systemd/system/parcel-cleanup-$lane.timer" <<S
[Unit]
Description=Parcel $lane maintenance schedule
StartLimitIntervalSec=0
[Timer]
OnBootSec=0.1s
OnUnitInactiveSec=0.2s
AccuracySec=10ms
[Install]
WantedBy=timers.target
S
done
cat > /etc/systemd/system/parcel-cleanup-current.service.d/20-compat.conf <<'S'
[Service]
EnvironmentFile=/etc/parcel/compat.env
S
systemctl daemon-reload
systemctl enable --now parcel-cleanup-current.timer parcel-cleanup-archive.timer
# Leave an interrupted real batch for the learner to inspect.
systemctl start --no-block parcel-export@nightly.service
for attempt in {1..15}; do
    if systemctl is-failed --quiet parcel-export@nightly.service; then exit 0; fi
    sleep 0.1
done
echo 'initial export was not interrupted' >&2
exit 1
