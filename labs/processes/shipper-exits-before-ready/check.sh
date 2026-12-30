#!/usr/bin/env bash
# SPOILER: preserve the backlog and vendor tool, then prove live transport across restart.
set -euo pipefail
python3 - <<'PY'
import hashlib
import json
import os
from pathlib import Path
import pwd
import secrets
import subprocess
import sys
import time

unit = 'harbor-shipper.service'
spool = Path('/var/spool/harbor-shipper')
output = Path('/var/log/harbor-shipper/received.log')
deadline = time.monotonic() + 8.5


def fail(message):
    print(message)
    sys.exit(1)


def systemctl(*args):
    return subprocess.check_output(['systemctl', *args, unit], text=True,
                                   stderr=subprocess.DEVNULL, timeout=2).strip()


def live():
    if systemctl('is-active') != 'active':
        return False
    pid = int(systemctl('show', '-p', 'MainPID', '--value'))
    status = Path(f'/proc/{pid}/status').read_text()
    uids = next(line.split()[1:] for line in status.splitlines() if line.startswith('Uid:'))
    if any(int(uid) == 0 for uid in uids):
        fail('The systemd service must run as a non-root user.')
    # Rootless root lacks SYS_PTRACE, so read the fd links as the service's own user.
    links = subprocess.run(['runuser', '-u', pwd.getpwuid(int(uids[0])).pw_name, '--', 'find', f'/proc/{pid}/fd',
                            '-type', 'l', '-printf', '%l\n'], capture_output=True, text=True, timeout=2).stdout
    return {str(path) for path in paths} <= set(links.splitlines())


def wait_for(predicate, message, seconds):
    until = min(deadline, time.monotonic() + seconds)
    while time.monotonic() < until:
        try:
            if predicate():
                return
        except (OSError, ValueError, subprocess.SubprocessError):
            pass
        time.sleep(0.1)
    fail(message)


def transport():
    probes = {}
    for path in secrets.SystemRandom().sample(paths, 5):
        token = 'delivery-' + secrets.token_hex(16)
        with path.open('a') as stream:
            stream.write(token + '\n')
        probes[path.name] = token
    def delivered():
        lines = set(output.read_text().splitlines())
        return live() and all(f'{name}: {token}' in lines for name, token in probes.items())
    wait_for(delivered, 'New spool lines did not reach the output through the active service.', 2.5)


try:
    baseline = json.loads(Path('/var/lib/harbor-audit/baseline.json').read_text())
    source = Path('/usr/local/libexec/harbor-shipper').read_bytes()
    if hashlib.sha256(source).hexdigest() != baseline['vendor_sha256']:
        fail('Restore the unmodified vendor program.')
    if {path.name for path in spool.iterdir()} != set(baseline['files']):
        fail('Preserve all 90 spool files in their original location.')
    paths = [spool / name for name in sorted(baseline['files'])]
    for path in paths:
        with path.open() as stream:
            if stream.read(len(baseline['files'][path.name])) != baseline['files'][path.name]:
                fail('Preserve the original spool contents.')
    wait_for(live, 'The non-root systemd service must stay active with all spool files open.', 1.5)
    transport()
    subprocess.run(['systemctl', 'restart', unit], check=True, timeout=2,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    wait_for(live, 'The service did not reopen every spool file after restart.', 1.5)
    transport()
except (OSError, ValueError, KeyError, subprocess.SubprocessError):
    fail('The service or required lab files are unavailable.')
print('The non-root service delivers the complete spool before and after restart.')
PY
