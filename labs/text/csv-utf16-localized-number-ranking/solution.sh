#!/usr/bin/env bash
# SPOILER: decode and parse the CSV, normalize counts, then rank in SQLite.
set -euo pipefail
python3 <<'PY'
import csv
import sqlite3

with open('/srv/audit/sites.csv', encoding='utf-16', newline='') as f:
    rows = list(csv.DictReader(f))
number = lambda value: int(value.replace('\u00a0', ''))
db = sqlite3.connect(':memory:')
db.execute('CREATE TABLE sites (site TEXT, capacity INTEGER, discrepancies INTEGER)')
db.executemany('INSERT INTO sites VALUES (?, ?, ?)',
               ((r['site'], number(r['capacity']), number(r['discrepancies'])) for r in rows))
site = db.execute('SELECT site FROM sites WHERE capacity < 48000 ORDER BY discrepancies DESC LIMIT 1').fetchone()[0]
with open('/srv/audit/selected-site.txt', 'w', encoding='utf-8', newline='') as f:
    f.write(site + '\n')
PY
