#!/usr/bin/env bash
# SPOILER: compare every surviving object with the deterministic original inventory.
set -euo pipefail
if ! podman exec -i "${LAB_PROJECT}_archive_1" python3 - <<'PY'
import json, os, sys
root = '/srv/archive/objects'
expected = {}
for i in range(1020):
    date = ('2020/12/31', '2021/04/01', '2024/03/31', '2024/04/01')[i % 4]
    if date < '2021/04/01': continue
    key = f'exports/{date}/batch-{i:04}.txt'
    expected[key] = dict(key=key, body=f'archive record {i}\n', metadata={'owner': f'team-{i % 7}', 'batch': str(i)}, storage='GLACIER' if date < '2024/04/01' else 'STANDARD')
for i in range(300):
    key = f'exports/0000/01/01/reference-{i:04}.txt'
    expected[key] = dict(key=key, body=f'reference {i}\n', metadata={'owner': 'records'}, storage='STANDARD')
for key in ('exports/notes.txt', 'exports/2023/02/30/invalid.txt', 'exports/2023/2/01/unpadded.txt', 'other/2020/01/01/keep.txt'):
    expected[key] = dict(key=key, body='unclassified: ' + key + '\n', metadata={'owner': 'records'}, storage='STANDARD')
try:
    actual = {}
    for name in os.listdir(root):
        with open(os.path.join(root, name)) as f: obj = json.load(f)
        if obj['key'] in actual: raise ValueError('duplicate key')
        actual[obj['key']] = obj
    if actual != expected: raise ValueError('inventory differs')
except (OSError, ValueError, KeyError, TypeError):
    print('archive objects, storage classes, content, or metadata do not match the retention policy', file=sys.stderr)
    sys.exit(1)
PY
then
  exit 1
fi
