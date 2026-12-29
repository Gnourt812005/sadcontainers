#!/usr/bin/env bash
# SPOILER: restore deployment configuration and ownership; rebuild the snapshot.
set -euo pipefail

rm /etc/systemd/system/holdings.service.d/deployment.conf
chown -R holdings:holdings /var/lib/holdings

python3 - <<'PY'
import csv
import os
from pathlib import Path

root = Path('/srv/holdings-audit')
events = {}
for journal in sorted((root / 'journals').glob('*.tsv')):
    with journal.open() as stream:
        for row in csv.DictReader(stream, delimiter='\t'):
            events.setdefault(row['event_id'], row)
cancelled = {row['reference'] for row in events.values()
             if row['kind'] == 'REVERSAL'}
balances = {}
for event_id, row in events.items():
    if row['kind'] == 'TRADE':
        instrument = row['instrument']
        balances.setdefault(instrument, 0)
        if event_id not in cancelled:
            balances[instrument] += int(row['quantity'])
temporary = root / 'balances.tsv.new'
temporary.write_text(''.join(f'{key}\t{balances[key]}\n' for key in sorted(balances)))
temporary.chmod(0o644)
os.replace(temporary, root / 'balances.tsv')
PY

systemctl daemon-reload
systemctl restart holdings.service
