#!/usr/bin/env bash
# SPOILER: compare archive names and modes, preserve new data, then exercise both accounts.
set -euo pipefail
fail() { echo "$*"; exit 1; }
sha256sum --check --status /var/backups/museum.tar.sha256 \
  || fail 'The backup archive must remain unchanged.'

python3 - <<'PY'
import grp
from pathlib import Path
import pwd
import stat
import subprocess
import sys
import tarfile
import time
import urllib.request

def require(ok, message):
    if not ok:
        sys.exit(message)

try:
    with tarfile.open('/var/backups/museum.tar') as archive:
        for entry in archive:
            path = Path('/srv') / entry.name
            actual = path.lstat()
            require(not path.is_symlink(), f'{path} must retain its archived type.')
            require(stat.S_ISDIR(actual.st_mode) if entry.isdir() else stat.S_ISREG(actual.st_mode),
                    f'{path} must retain its archived type.')
            require(actual.st_uid == pwd.getpwnam(entry.uname).pw_uid and
                    actual.st_gid == grp.getgrnam(entry.gname).gr_gid and
                    stat.S_IMODE(actual.st_mode) == entry.mode,
                    f'{path} does not match the archived owner, group and mode.')
        original = archive.extractfile('museum/bookings/ledger.csv').read()
        audit = archive.extractfile('museum/audit/daily.csv').read()

    ledger = Path('/srv/museum/bookings/ledger.csv')
    before = ledger.read_bytes()
    require(before.startswith(original + b'B402,3\nB403,2\n'),
            'Existing bookings, including those made after the restore, must remain in order.')
    pid = int(subprocess.check_output(
        ['systemctl', 'show', '-p', 'MainPID', '--value', 'museum-booking.service']))
    require(pid > 0, 'The booking service must be running.')
    status = Path(f'/proc/{pid}/status').read_text().splitlines()
    uids = next(line.split()[1:] for line in status if line.startswith('Uid:'))
    require(all(int(uid) == pwd.getpwnam('museum-booking').pw_uid for uid in uids),
            'The booking service must run as museum-booking.')

    result = subprocess.run(['runuser', '-u', 'museum-audit', '--', 'python3', '-c',
        'from pathlib import Path; p=Path("/srv/museum/audit"); '
        'assert "daily.csv" in [f.name for f in p.iterdir()]; '
        'import sys; sys.stdout.buffer.write((p/"daily.csv").read_bytes())'],
        capture_output=True, timeout=1)
    require(result.returncode == 0 and result.stdout == audit,
            'The auditor must list its folder and read the original daily report.')

    token = f'check-{time.time_ns()},1'.encode()
    for attempt in range(8):
        try:
            request = urllib.request.Request('http://127.0.0.1:8864/', data=token, method='POST')
            opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
            with opener.open(request, timeout=0.4) as response:
                require(response.status == 201, 'The booking service did not accept a booking.')
            break
        except OSError:
            if attempt == 7:
                sys.exit('The booking service cannot save a fresh booking.')
            time.sleep(0.2)
    after = ledger.read_bytes()
    require(after.startswith(before) and token + b'\n' in after[len(before):].splitlines(keepends=True),
            'The booking service must append the new booking without losing existing records.')
except (OSError, KeyError, ValueError, tarfile.TarError, subprocess.SubprocessError) as error:
    sys.exit(f'Could not verify the restored service: {error}')
print('Archive metadata, booking history, service saves and auditor access are healthy.')
PY
