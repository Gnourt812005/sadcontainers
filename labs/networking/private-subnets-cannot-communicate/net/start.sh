#!/usr/bin/env bash
# Apply this host's static routes, then start its service.
set -euo pipefail
while read -r subnet via gateway; do
  [[ -n ${subnet:-} ]] || continue
  ip route replace "$subnet" "$via" "$gateway"
done < "/net/$1.routes"
exec python3 /net/service.py
