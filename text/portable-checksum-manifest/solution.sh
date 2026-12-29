#!/usr/bin/env bash
# SPOILER: use POSIX shell syntax and hash file contents through stdin.
set -euo pipefail
cat > /srv/manifest/manifest.sh <<'S'
#!/bin/sh
export LC_ALL=C
while IFS= read -r file_name || [ -n "$file_name" ]; do
  bytes=$(wc -c < "$file_name")
  bytes=$((bytes + 0))
  digest=$(sha256sum < "$file_name")
  digest=${digest%% *}
  printf '%s|%s|%s\n' "$file_name" "$bytes" "$digest"
done < "$1" | sort
S
