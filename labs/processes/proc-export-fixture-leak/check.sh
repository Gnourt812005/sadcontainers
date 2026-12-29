#!/usr/bin/env bash
# SPOILER: exercise two batches against live process state, including zombie collection.
set -euo pipefail
fail() { echo "$1"; exit 1; }
systemctl is-active --quiet batch-supervisor.service || fail 'the supervisor is not active'
systemctl is-active --quiet worker-monitor.service || fail 'the monitor is not active'
pid=$(systemctl show -p MainPID --value batch-supervisor.service)
[[ $pid =~ ^[1-9][0-9]*$ ]] || fail 'the supervisor has no main process'
SUPERVISOR_PID=$pid /usr/bin/python3 - <<'PY'
import json
import os
from pathlib import Path
import time
import urllib.request

pid = int(os.environ['SUPERVISOR_PID'])

def children():
    states = []
    for entry in Path('/proc').iterdir():
        if not entry.name.isdigit():
            continue
        try:
            fields = dict(line.split(':', 1) for line in (entry / 'status').read_text().splitlines() if ':' in line)
            if int(fields.get('PPid', '0').strip()) == pid:
                states.append(fields['State'].strip()[0])
        except (FileNotFoundError, ProcessLookupError, PermissionError):
            continue
    return states

def count():
    with urllib.request.urlopen('http://127.0.0.1:18762/', timeout=1) as response:
        return json.load(response)['live_workers']

def wait_for(predicate, seconds, message):
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        try:
            if predicate():
                return
        except OSError:
            pass
        time.sleep(0.1)
    raise RuntimeError(message)

def batch(n):
    request = urllib.request.Request(f'http://127.0.0.1:18761/jobs/{n}', data=b'', method='POST')
    with urllib.request.urlopen(request, timeout=1) as response:
        if response.status != 202:
            raise RuntimeError('supervisor did not accept jobs')
    def running():
        states = children()
        return len(states) == n and all(state != 'Z' for state in states) and count() == n
    wait_for(running, 1, 'monitor did not report the live batch')
    # The deadline starts when the jobs are created, allowing three seconds for reaping.
    wait_for(lambda: not children() and count() == 0, 3, 'completed children remain or the monitor count is stale')

try:
    wait_for(lambda: not children() and count() == 0, 1, 'monitor does not report an idle supervisor')
    batch(3)
    batch(2)
except Exception as exc:
    print(f'workload check failed: {exc}')
    raise SystemExit(1)
PY
[[ $(systemctl show -p MainPID --value batch-supervisor.service) == "$pid" ]] || fail 'the supervisor restarted during the workload'
systemctl is-active --quiet batch-supervisor.service || fail 'the supervisor stopped during the workload'
echo 'worker counts and child collection are correct'
