#!/usr/bin/env bash
# SPOILER: startup exhausts descriptors, then encounters missing checkpoint storage.
set -euo pipefail

id harbor >/dev/null 2>&1 || useradd --system --home-dir /var/lib/harbor-shipper --shell /usr/sbin/nologin harbor
install -d /usr/local/libexec /var/spool/harbor-shipper /var/lib/harbor-shipper
install -d -m 700 /var/lib/harbor-audit
install -d -o harbor -g harbor /var/log/harbor-shipper
cat > /usr/local/libexec/harbor-shipper <<'PY'
#!/usr/bin/python3
"""Harbor spool transport, release 2.4."""
import json
import os
import signal
import sys
import time
from pathlib import Path


running = True


def stop(signum, frame):
    global running
    running = False


signal.signal(signal.SIGTERM, stop)


def run():
    streams = {path.name: path.open() for path in sorted(Path('/var/spool/harbor-shipper').glob('*.log'))}
    checkpoint = os.open('/var/lib/harbor-shipper/checkpoints/state.json', os.O_RDWR | os.O_CREAT, 0o640)
    with os.fdopen(checkpoint, 'r+') as state:
        state.seek(0)
        saved = state.read()
        offsets = json.loads(saved) if saved else {}
        for name, stream in streams.items():
            stream.seek(offsets.get(name, 0))
        with open('/var/log/harbor-shipper/received.log', 'a', buffering=1) as output:
            while running:
                for name, stream in streams.items():
                    for line in stream:
                        output.write(f'{name}: {line}')
                    offsets[name] = stream.tell()
                state.seek(0)
                json.dump(offsets, state)
                state.truncate()
                state.flush()
                time.sleep(0.1)


try:
    run()
except OSError:
    print('startup failed (code 7)', file=sys.stderr)
    sys.exit(7)
PY
chmod 755 /usr/local/libexec/harbor-shipper
python3 - <<'PY'
import hashlib
import json
from pathlib import Path
spool = Path('/var/spool/harbor-shipper')
files = {}
for number in range(1, 91):
    path = spool / f'batch-{number:03}.log'
    text = f'2026-11-20T09:00:00Z batch={number} accepted\n'
    path.write_text(text)
    files[path.name] = text
source = Path('/usr/local/libexec/harbor-shipper').read_bytes()
Path('/var/lib/harbor-audit/baseline.json').write_text(json.dumps({
    'files': files, 'vendor_sha256': hashlib.sha256(source).hexdigest(),
}))
PY
cat > /etc/systemd/system/harbor-shipper.service <<'UNIT'
[Unit]
Description=Harbor spool transport
After=local-fs.target

[Service]
Type=simple
User=harbor
Group=harbor
ExecStart=/usr/local/libexec/harbor-shipper
LimitNOFILE=48
Restart=no

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable harbor-shipper.service >/dev/null
systemctl start harbor-shipper.service || true
# Return only once the startup failure is stable.
for attempt in {1..30}; do
    state=$(systemctl show -p ActiveState --value harbor-shipper.service)
    if [[ $state == failed ]]; then exit 0; fi
    sleep 0.1
done
echo 'The service did not reach its expected startup state.' >&2
exit 1
