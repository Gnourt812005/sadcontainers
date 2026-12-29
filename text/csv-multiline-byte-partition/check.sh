#!/usr/bin/env bash
# SPOILER: compare parsed records and actual byte sizes against the source export.
set -euo pipefail
python3 - <<'PY'
import csv
import io
import os
import sys

source = '/opt/dispatch/export.csv'
directory = '/home/learner/upload-parts'
names = [f'part-{i:02d}.csv' for i in range(1, 7)]

def fail(reason):
    print(reason)
    sys.exit(1)

def read_csv(path):
    with open(path, encoding='utf-8', newline='') as f:
        return list(csv.reader(f, strict=True))

def serialized_size(row):
    buf = io.StringIO(newline='')
    csv.writer(buf, lineterminator='\n').writerow(row)
    return len(buf.getvalue().encode('utf-8'))

try:
    original = read_csv(source)
    if len(original) < 2:
        fail('the source export has no records')
    if sorted(os.listdir(directory)) != names:
        fail('upload-parts must contain exactly the six numbered CSV files')
    sizes = []
    records = []
    for name in names:
        path = os.path.join(directory, name)
        if not os.path.isfile(path):
            fail(f'{name} is not a file')
        sizes.append(os.path.getsize(path))
        if sizes[-1] > 24 * 1024:
            fail(f'{name} exceeds 24 KiB')
        rows = read_csv(path)
        if len(rows) < 2 or rows[0] != original[0]:
            fail(f'{name} needs the original header and at least one record')
        records.extend(rows[1:])
    if records != original[1:]:
        fail('upload records differ from the source or are out of order')
    if max(sizes) - min(sizes) > max(map(serialized_size, original[1:])):
        fail('upload file sizes are not balanced')
except (OSError, UnicodeError, csv.Error) as exc:
    fail(f'cannot read CSV files: {exc}')
PY
