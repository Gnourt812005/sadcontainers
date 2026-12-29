#!/usr/bin/env bash
# SPOILER: exercise exports, persistent launcher settings, and real deadline cleanup.
set -euo pipefail
/usr/bin/python3 - <<'PY'
import hashlib
from pathlib import Path
import subprocess
import sys
import time
import uuid

ROOT = Path('/var/lib/parcel')
RUN = Path('/run/parcel/maintenance')
LANES = ('current', 'archive')
TOKEN = 'verify-' + uuid.uuid4().hex[:12]
END = time.monotonic() + 9.0


def fail(message):
    raise RuntimeError(message)


def ctl(*args):
    remaining = END - time.monotonic()
    if remaining <= 0:
        fail('verification exceeded its deadline')
    result = subprocess.run(['systemctl', *args], capture_output=True, text=True,
                            timeout=min(remaining, 2.0))
    if result.returncode:
        fail('systemd operation failed: ' + ' '.join(args))
    return result.stdout.strip()


def read_log(lane):
    path = Path('/var/log/parcel') / (lane + '.log')
    return path.read_text().splitlines() if path.exists() else []


def wait_until(predicate, seconds, reason):
    deadline = min(END, time.monotonic() + seconds)
    while time.monotonic() < deadline:
        if predicate():
            return
        time.sleep(0.04)
    fail(reason)


try:
    exporter = Path('/usr/local/libexec/parcel-export')
    if hashlib.sha256(exporter.read_bytes()).hexdigest() != '246546e80f8dd5acde0ca382caa96c3766d44c8465aecbf9cb2ab64d3ac28423':
        fail('exporter program was changed')
    manifest = ROOT / 'input/manifest.sha256'
    if hashlib.sha256(manifest.read_bytes()).hexdigest() != '884b0a17c9d7ddf178aff082c1be3fd9356332b2d50eb6d60f11724bee51356f':
        fail('input manifest was changed')
    entries = [line.split() for line in manifest.read_text().splitlines()]
    for digest, name in entries:
        if hashlib.sha256((ROOT / 'input' / name).read_bytes()).hexdigest() != digest:
            fail('input no longer matches the manifest')

    # Reload/restart makes a repair confined to the current process environment fail.
    # A container restart itself would kill this stdin-based checker; enablement and
    # boot-time runtime-directory creation cover its persistent prerequisites here.
    ctl('daemon-reload')
    for lane in LANES:
        unit = f'parcel-cleanup-{lane}'
        if ctl('is-enabled', unit + '.timer') != 'enabled':
            fail(lane + ' maintenance must be enabled persistently')
        for suffix in ('.timer', '.service'):
            fragment = ctl('show', unit + suffix, '-p', 'FragmentPath', '--value')
            if not fragment.startswith('/etc/systemd/system/'):
                fail(lane + ' launcher must have a persistent unit')
    ctl('restart', *(f'parcel-cleanup-{lane}.timer' for lane in LANES))
    ctl('restart', *(f'parcel-cleanup-{lane}.service' for lane in LANES))
    initial = {lane: len(read_log(lane)) for lane in LANES}

    for number in range(3):
        batch = TOKEN + '-' + str(number)
        unit = 'parcel-export@' + batch + '.service'
        target = ROOT / 'exports' / batch
        ctl('start', '--no-block', unit)

        def completed():
            state = ctl('show', unit, '-p', 'ActiveState', '--value')
            if state == 'failed':
                fail('an export was interrupted during maintenance')
            return state == 'inactive' and (target / 'complete').exists()

        wait_until(completed, 1.9, 'an export did not finish')
        if ctl('show', unit, '-p', 'Result', '--value') != 'success':
            fail('export service did not finish successfully')
        if (target / 'complete').read_text() != batch + '\n':
            fail('export completion record is invalid')
        for digest, name in entries:
            path = target / name
            if not path.is_file() or hashlib.sha256(path.read_bytes()).hexdigest() != digest:
                fail('export artifacts do not match the input manifest')

    for lane in LANES:
        finished = [line for line in read_log(lane)[initial[lane]:]
                    if line.startswith('finished request=scheduled ')]
        if len(finished) < 3:
            fail(lane + ' maintenance did not run across multiple intervals')
        ctl('is-active', f'parcel-cleanup-{lane}.timer')
        result = ctl('show', f'parcel-cleanup-{lane}.service', '-p', 'Result', '--value')
        if result != 'success':
            fail(lane + ' maintenance service failed: ' + result)

    # Workers acknowledge entering the stalled state themselves. This evidence
    # survives termination, so polling need not catch a worker during its 300 ms life.
    offsets = {lane: len(read_log(lane)) for lane in LANES}
    for lane in LANES:
        (RUN / (lane + '.stall')).write_text(TOKEN + '\n')
    started = time.monotonic()

    def cleaned():
        for lane in LANES:
            lines = read_log(lane)[offsets[lane]:]
            terminated = False
            for line in lines:
                if not line.startswith('stalled request=' + TOKEN + ' '):
                    continue
                pid = int(line.split('pid=')[1])
                launched = f'started request={TOKEN} pid={pid}'
                finished = f'finished request={TOKEN} pid={pid} status=143'
                if launched in lines and finished in lines and not Path(f'/proc/{pid}').exists():
                    terminated = True
                    break
            if not terminated:
                return False
        return True

    try:
        wait_until(cleaned, 1.35, 'stalled-worker cleanup timed out')
    except RuntimeError:
        details = []
        for lane in LANES:
            records = [line for line in read_log(lane)[offsets[lane]:] if TOKEN in line]
            details.append(lane + ': ' + ('; '.join(records[-6:]) or 'no stalled run'))
        fail('stalled-worker cleanup timed out (' + ' | '.join(details) + ')')
    if time.monotonic() - started > 1.35:
        fail('maintenance cleanup exceeded its deadline')
except (RuntimeError, OSError, ValueError, subprocess.SubprocessError) as error:
    print(str(error).splitlines()[0])
    sys.exit(1)
finally:
    for lane in LANES:
        flag = RUN / (lane + '.stall')
        if flag.exists() and flag.read_text().strip() == TOKEN:
            flag.unlink()
PY
