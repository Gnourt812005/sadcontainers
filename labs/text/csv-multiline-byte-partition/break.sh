#!/usr/bin/env bash
# SPOILER: generate an export with records that span lines and contain UTF-8 text.
set -euo pipefail
mkdir -p /opt/dispatch
python3 - <<'PY'
import csv
import secrets

with open('/opt/dispatch/export.csv', 'w', encoding='utf-8', newline='') as f:
    writer = csv.writer(f, lineterminator='\n')
    writer.writerow(['id', 'customer', 'message', 'reference'])
    for i in range(1, 361):
        writer.writerow([f'{i:04d}', 'Café 東京',
                         'Delivery notes: "handle carefully"\nLeave at reception.',
                         secrets.token_hex(140)])
PY
chmod 444 /opt/dispatch/export.csv
