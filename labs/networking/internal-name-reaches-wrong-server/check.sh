#!/usr/bin/env bash
# SPOILER: require DNS resolution without a pin, while preserving the shared alias and services.
set -euo pipefail
status=0
timeout 9s python3 - <<'PY' || status=$?
import re
import subprocess
import sys
from pathlib import Path

CATALOG = 'catalog.cedar.test'
PRINTER = 'printer.cedar.test'
OLD = 'Cedar supply prices 2026\nCrate: 18 credits\n'
NEW = 'Cedar supply prices 2027\nCrate: 21 credits\n'


def require(ok, reason):
    if not ok:
        print(reason)
        sys.exit(1)


def run(*args):
    try:
        return subprocess.run(args, capture_output=True, text=True, timeout=0.9, check=True).stdout
    except (OSError, subprocess.SubprocessError):
        return ''


def records(path):
    return [line.split('#', 1)[0].split() for line in Path(path).read_text().splitlines()
            if line.split('#', 1)[0].strip()]


def addresses(name, source=None):
    args = ['getent'] + (['-s', source] if source else []) + ['ahostsv4', name]
    return {line.split()[0] for line in run(*args).splitlines() if line.split()}


def response(host, address, body):
    # Check curl's actual peer as well as the document, so a substitute response fails.
    result = run('curl', '--noproxy', '*', '--fail', '--silent', '--max-time', '0.7',
                 '--write-out', '\n%{remote_ip}', f'http://{host}/prices.txt')
    return result == body + '\n' + address


try:
    require(records('/etc/cedar-dns.hosts') == [['127.0.0.23', CATALOG]],
            'The original DNS zone data must be preserved.')
    answer = run('dig', '@127.0.0.1', CATALOG, 'A', '+short', '+time=1', '+tries=1')
    require(answer.strip() == '127.0.0.23', 'The local DNS resolver must serve the current catalog address.')
    for fields in records('/etc/hosts'):
        require(not any(name.lower().rstrip('.') == CATALOG for name in fields[1:]),
                'The catalog still has a local address override.')
    require(not addresses(CATALOG, 'files'), 'The catalog still has a local-file address override.')
    hosts_rules = [line.split('#', 1)[0] for line in Path('/etc/nsswitch.conf').read_text().splitlines()
                   if re.match(r'^\s*hosts\s*:', line)]
    require(len(hosts_rules) == 1 and 'files' in hosts_rules[0].split(':', 1)[1].split(),
            'Local-file name resolution must remain enabled.')
    require(addresses(CATALOG, 'dns') == {'127.0.0.23'} and addresses(CATALOG) == {'127.0.0.23'},
            'The catalog must resolve through DNS to the current server.')
    require(addresses(PRINTER) == {'127.0.0.22'} and addresses(PRINTER, 'files') == {'127.0.0.22'},
            'The local printer name must keep its original address.')
    require(response('127.0.0.22', '127.0.0.22', OLD), 'The archive server or its price list changed.')
    require(response('127.0.0.23', '127.0.0.23', NEW), 'The current server or its price list changed.')
    require(response(CATALOG, '127.0.0.23', NEW), 'The catalog URL must return the current price list.')
    require(response(PRINTER, '127.0.0.22', OLD), 'The printer URL must keep returning the archive price list.')
except OSError:
    print('Required name-service data is unavailable.')
    sys.exit(1)
print('Catalog and printer names reach their expected services.')
PY
if [[ $status == 124 ]]; then echo 'Name-service checks timed out.'; fi
exit "$status"
