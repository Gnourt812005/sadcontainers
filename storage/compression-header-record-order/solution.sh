#!/usr/bin/env bash
# SPOILER: group similar data rows while keeping the header first, then compress.
set -euo pipefail
{ head -n 1 /srv/inventory/export.csv; tail -n +2 /srv/inventory/export.csv | LC_ALL=C sort; } | xz -9 > /srv/inventory/upload
