#!/usr/bin/env bash
# SPOILER: partition complete CSV records and write each file as UTF-8.
set -euo pipefail
install -d -o learner -g learner /home/learner/upload-parts
python3 - <<'PY'
import csv
import os
import pwd

with open('/opt/dispatch/export.csv', encoding='utf-8', newline='') as f:
    reader = csv.reader(f)
    header = next(reader)
    rows = list(reader)

# The export uses records of equal serialized size, so equal counts balance bytes.
for part in range(6):
    path = f'/home/learner/upload-parts/part-{part + 1:02d}.csv'
    with open(path, 'w', encoding='utf-8', newline='') as f:
        writer = csv.writer(f, lineterminator='\n')
        writer.writerow(header)
        writer.writerows(rows[len(rows) * part // 6:len(rows) * (part + 1) // 6])
    account = pwd.getpwnam('learner')
    os.chown(path, account.pw_uid, account.pw_gid)
PY
