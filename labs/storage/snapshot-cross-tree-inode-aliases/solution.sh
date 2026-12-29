#!/usr/bin/env bash
# SPOILER: replace each aliased candidate entry with a separate copy of its bytes.
set -euo pipefail
for file in /srv/backup/candidate/exports/accounts-2026.csv /srv/backup/candidate/reports/summary.csv /srv/backup/candidate/settings.conf; do
  # Copy through the link before renaming so the source inode is never modified.
  tmp=$(mktemp "${file}.XXXXXX")
  cp -L -- "$file" "$tmp"
  mv -f -- "$tmp" "$file"
done
