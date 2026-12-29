#!/usr/bin/env bash
# SPOILER: independently rank the source rows and compare the exact answer bytes.
set -euo pipefail
fail() { echo "$1"; exit 1; }
[[ -f /srv/audit/sites.csv ]] || fail 'the source export is missing'
[[ $(sha256sum /srv/audit/sites.csv | cut -d ' ' -f 1) == "$(cat /var/lib/audit-lab/source.sha256)" ]] || fail 'the source export changed'
[[ -f /srv/audit/selected-site.txt ]] || fail 'the selected site file is missing'
if ! python3 <<'PY'
import csv
from pathlib import Path

try:
    with open('/srv/audit/sites.csv', encoding='utf-16', newline='') as f:
        rows = list(csv.DictReader(f))
    number = lambda value: int(value.replace('\u00a0', ''))
    eligible = [r for r in rows if number(r['capacity']) < 48000]
    top = max(number(r['discrepancies']) for r in eligible)
    winners = [r['site'] for r in eligible if number(r['discrepancies']) == top]
    expected = (winners[0] + '\n').encode('utf-8') if len(winners) == 1 else None
    if expected is None or Path('/srv/audit/selected-site.txt').read_bytes() != expected:
        raise ValueError('answer mismatch')
except (OSError, ValueError, KeyError, UnicodeError, csv.Error):
    raise SystemExit(1)
PY
then fail 'the selected site is incorrect or its encoding or newline is wrong'; fi
echo 'audit selection is correct'
