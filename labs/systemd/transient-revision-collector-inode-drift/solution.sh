#!/usr/bin/env bash
# SPOILER: consume the replayable feed, reject older records, and publish atomically to the live directory.
set -euo pipefail
systemctl disable --now revision-sample.timer
systemctl stop revision-sample.service revision-collector.service
rm -f /etc/systemd/system/revision-collector.service.d/environment.conf
# Retain the dashboard HTTP implementation, replacing the collection loop.
sed '/^else:/,$d' /opt/delivery/collector.py > /opt/delivery/collector.py.new
cat >> /opt/delivery/collector.py.new <<'PY'
else:
    import socket
    output = Path(os.environ.get('OUTPUT_DIR', '/var/lib/delivery-dashboard'))
    output.mkdir(parents=True, exist_ok=True)
    destination = output / 'current.json'
    try:
        highest = json.loads(destination.read_text())['revision']
    except (OSError, ValueError, KeyError):
        highest = -1
    while True:
        try:
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as connection:
                connection.connect('/run/revision-publisher/feed.sock')
                with connection.makefile('r') as stream:
                    for line in stream:
                        record = json.loads(line)
                        if record['revision'] <= highest:
                            continue
                        temporary = output / 'current.tmp'
                        temporary.write_text(json.dumps(record) + '\n')
                        temporary.replace(destination)
                        highest = record['revision']
        except (OSError, ValueError):
            pass
        time.sleep(0.05)
PY
mv /opt/delivery/collector.py.new /opt/delivery/collector.py
systemctl daemon-reload
systemctl enable --now revision-publisher.service revision-collector.service delivery-dashboard.service
systemctl restart delivery-dashboard.service
