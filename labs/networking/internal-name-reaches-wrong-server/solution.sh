#!/usr/bin/env bash
# SPOILER: remove only the catalog alias, preserving the printer and mounted hosts inode.
set -euo pipefail
python3 - <<'PY'
from pathlib import Path
p = Path('/etc/hosts')
lines = []
for line in p.read_text().splitlines():
    data, marker, comment = line.partition('#')
    fields = data.split()
    if len(fields) > 1:
        aliases = [name for name in fields[1:] if name.lower().rstrip('.') != 'catalog.cedar.test']
        if aliases != fields[1:]:
            line = (' '.join([fields[0], *aliases]) if aliases else '')
            if marker:
                line += ' #' + comment
    lines.append(line)
with p.open('w') as hosts:
    hosts.write('\n'.join(lines) + '\n')
PY
