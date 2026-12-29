#!/usr/bin/env bash
# SPOILER: verify twelve genuine live revisions, monotonic output, replay, and persistent service recovery.
set -euo pipefail
/usr/bin/python3 - <<'PY'
import hashlib
import json
import subprocess
import time
import urllib.request
from pathlib import Path


def fail(message):
    print(message, flush=True)
    raise SystemExit(1)


def systemctl(*args):
    try:
        subprocess.run(['systemctl', *args], check=True, timeout=1.5,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except (subprocess.SubprocessError, OSError):
        fail('the delivery services must be enabled and recover after restart')


EXPECTED_PUBLISHER = 'a5a2aa8a84113ef208a812258fe39570bad148686e83ccdca6f8e33933a72550'
try:
    actual = hashlib.sha256(Path('/opt/delivery/publisher.py').read_bytes()).hexdigest()
except OSError:
    fail('the publisher program is missing')
if actual != EXPECTED_PUBLISHER:
    fail('restore the publisher program; its cadence and data must remain intact')
services = ['revision-publisher.service', 'revision-collector.service', 'delivery-dashboard.service']
for service in services:
    systemctl('is-enabled', service)
# Reload and restart from disk: a manually launched collector or runtime-only
# change must not substitute for configuration that survives boot.
systemctl('daemon-reload')
systemctl('restart', *services)
checkpoint = Path('/var/lib/revision-publisher/latest.json')
start = time.monotonic()
deadline = start + 6.5
baseline = None
expected = {}
seen = set()
highest = -1
restarted = set()
restart_jobs = []
last_error = 'the dashboard is not following live revisions'
opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
while time.monotonic() < deadline:
    now = time.monotonic()
    try:
        reference = json.loads(checkpoint.read_text())
        revision = reference['revision']
        if baseline is None:
            baseline = revision
        if revision > baseline and len(expected) < 12:
            expected.setdefault(revision, (reference['delivery'], now + 1.0))
        with opener.open('http://127.0.0.1:9276/', timeout=0.12) as response:
            record = json.load(response)
        current = record['revision']
        if not isinstance(current, int) or current < highest:
            fail('the dashboard revision regressed')
        highest = current
        seen.add((current, record['delivery']))
    except (OSError, ValueError, KeyError, TypeError):
        last_error = 'the dashboard must continuously serve valid revision JSON'
    for revision, (delivery, limit) in expected.items():
        if (revision, delivery) not in seen and now > limit:
            fail('a producer revision did not reach HTTP within one second')
    # Restart without blocking observation of short-lived producer revisions.
    for count, service in [(4, 'revision-publisher.service'), (8, 'revision-collector.service')]:
        delivered = expected and all((r, d) in seen for r, (d, _) in expected.items())
        if len(expected) >= count and delivered and service not in restarted:
            restarted.add(service)
            restart_jobs.append(subprocess.Popen(['systemctl', 'restart', service],
                                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL))
    if len(expected) == 12 and all((r, d) in seen for r, (d, _) in expected.items()):
        if any(job.poll() is None for job in restart_jobs):
            time.sleep(0.015)
            continue
        if any(job.returncode != 0 for job in restart_jobs):
            fail('a delivery service failed to restart')
        for service in services:
            systemctl('is-active', service)
        print('twelve live revisions arrived in order across producer and collector restarts')
        raise SystemExit(0)
    time.sleep(0.015)
fail(last_error)
PY
