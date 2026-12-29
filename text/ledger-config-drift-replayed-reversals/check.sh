#!/usr/bin/env bash
# SPOILER: independently reconcile preserved journals and query a fresh service process.
set -euo pipefail

python3 - <<'PY'
import hashlib
import json
import pwd
import secrets
import subprocess
import sys
import time
import urllib.request
from pathlib import Path


def require(condition, message):
    if not condition:
        raise ValueError(message)


def verify():
    root = Path('/srv/holdings-audit')
    hashes = {
        'morning.tsv': '1118f6e17442b3e1c231528f7205031f220dd225b493ae522a1da18d6780a6ae',
        'evening.tsv': '2ae1c0956a3f015c0d6c77d9f8e4769db01b79aa619142cbd73f274cdc3a5bde',
    }
    journals = root / 'journals'
    require({p.name for p in journals.iterdir()} == set(hashes),
            'the source journal set has changed')
    for name, digest in hashes.items():
        require(hashlib.sha256((journals / name).read_bytes()).hexdigest() == digest,
                f'source journal {name} has changed')
    program = Path('/usr/local/libexec/holdings-server.py')
    require(hashlib.sha256(program.read_bytes()).hexdigest() ==
            '1b31ed3e0c7066ecab51e2abeeacccca00cfa9fe5c7232f82d3ab93092a0fbf4',
            'the service program has changed')

    # A set collapses delivery retries; reversal references cancel trades globally.
    rows = set()
    for name in hashes:
        rows.update(tuple(line.split('\t'))
                    for line in (journals / name).read_text().splitlines()[1:])
    trades = {row[0]: (row[2], int(row[3])) for row in rows if row[1] == 'TRADE'}
    reversals = {row[4] for row in rows if row[1] == 'REVERSAL'}
    instruments = sorted({instrument for instrument, _ in trades.values()})
    expected = ''.join(
        f'{instrument}\t{sum(quantity for event, (symbol, quantity) in trades.items() if symbol == instrument and event not in reversals)}\n'
        for instrument in instruments).encode()
    require((root / 'balances.tsv').read_bytes() == expected,
            'balances.tsv does not exactly match the reconciled journals')

    # Restart rules out an obsolete in-memory snapshot and a transient manual launch.
    result = subprocess.run(['systemctl', 'restart', 'holdings.service'],
                            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                            timeout=3)
    require(result.returncode == 0, 'holdings.service could not restart')
    uid = pwd.getpwnam('holdings').pw_uid
    challenge = secrets.token_hex(16)
    http = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    deadline = time.monotonic() + 3
    last_error = 'the restarted service is not answering'
    while time.monotonic() < deadline:
        try:
            pid = int(subprocess.check_output(
                ['systemctl', 'show', '-p', 'MainPID', '--value', 'holdings.service'],
                timeout=0.5).strip())
            require(pid > 0, 'holdings.service has no running main process')
            status = Path(f'/proc/{pid}/status').read_text().splitlines()
            credentials = next(line for line in status if line.startswith('Uid:'))
            require(all(int(value) == uid for value in credentials.split()[1:]),
                    'holdings.service must run under its dedicated account')
            require(str(program).encode() in Path(f'/proc/{pid}/cmdline').read_bytes().split(b'\0'),
                    'the service main process is not the holdings program')
            with http.open(f'http://127.0.0.1:8873/health?challenge={challenge}', timeout=0.3) as response:
                receipt = json.load(response)
            require(receipt == {'pid': pid, 'uid': uid, 'challenge': challenge},
                    'the query endpoint is not served by the current holdings process')
            with http.open('http://127.0.0.1:8873/balances', timeout=0.3) as response:
                require(response.read() == expected,
                        'the restarted service is serving an incorrect snapshot')
            require((root / 'balances.tsv').read_bytes() == expected,
                    'the saved snapshot changed during restart')
            return
        except (OSError, ValueError, subprocess.SubprocessError) as error:
            last_error = str(error)
            time.sleep(0.1)
    raise ValueError(last_error)


try:
    verify()
except Exception as error:
    print('FAIL: ' + ' '.join(str(error).splitlines()))
    sys.exit(1)
print('PASS: preserved journals, reconciled balances, and restarted holdings service agree')
PY
