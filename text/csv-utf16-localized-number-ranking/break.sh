#!/usr/bin/env bash
# SPOILER: generate a localized audit export and its import instructions.
set -euo pipefail
mkdir -p /srv/audit /var/lib/audit-lab
chmod 755 /srv/audit /var/lib/audit-lab
python3 <<'PY'
import csv
import random

# Each run has a unique winner, while high-count and boundary rows test filtering.
rng = random.SystemRandom()
names = ['North, Receiving', 'Cedar Depot', 'Harbor, Annex', 'West Yard', 'Central Hub']
rng.shuffle(names)
rows = [
    (names[0], rng.randrange(12000, 20000), rng.randrange(1000, 3000)),
    (names[1], rng.randrange(22000, 35000), rng.randrange(4000, 6000)),
    (names[2], rng.randrange(38000, 47000), rng.randrange(7000, 9000)),
    (names[3], 48000, rng.randrange(14000, 16000)),
    (names[4], rng.randrange(50000, 65000), rng.randrange(18000, 22000)),
]
rng.shuffle(rows)
def localized(n):
    return f'{n:,}'.replace(',', '\u00a0')
with open('/srv/audit/sites.csv', 'w', encoding='utf-16le', newline='') as f:
    f.write('\ufeff')
    writer = csv.writer(f, lineterminator='\r\n')
    writer.writerow(['site', 'capacity', 'discrepancies'])
    writer.writerows((name, localized(cap), localized(count)) for name, cap, count in rows)
PY
sha256sum /srv/audit/sites.csv | awk '{print $1}' > /var/lib/audit-lab/source.sha256
chmod 644 /srv/audit/sites.csv
chmod 600 /var/lib/audit-lab/source.sha256
cat > /srv/audit/import.txt <<'EOF'
Warehouse audit export import

Load the UTF-8 CSV into SQLite using its header as column names:

    sqlite3 audit.db
    .mode csv
    .import /srv/audit/sites.csv sites

The capacity and discrepancies columns are counts of units.
EOF
chmod 644 /srv/audit/import.txt
chown learner:learner /srv/audit
