#!/usr/bin/env bash
# SPOILER: adapt the source collation and replace the missing view owner during import.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
tar -xzf /srv/restore/reporting-backup.tar.gz -C "$work"
for dump in dispatch billing; do
  sed -e 's/utf8mb4_0900_ai_ci/utf8mb4_unicode_ci/g' \
      -e 's/`archive_report`@`localhost`/`root`@`localhost`/g' "$work/$dump.sql" | mysql
done
