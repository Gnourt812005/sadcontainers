#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
set -u
feed=/var/lib/shop/feed/prices.csv
mirror=/srv/ftp-mirror/prices_latest.csv

# 1. The price list is the mirror's file, byte for byte. Typing or copying a file in by hand
#    can make this pass only if the content is really identical.
[[ -f $feed ]] || { echo "no price list at $feed"; exit 1; }
cmp -s "$feed" "$mirror" || { echo "the price list at $feed is not the mirror's file"; exit 1; }

# 2. The sync job itself must have succeeded on its last run. A file put in by hand leaves
#    the failed run recorded here (Result=exit-code), so it does not pass.
result=$(systemctl show -p Result --value pricelist-sync.service)
[[ $result == success ]] || { echo "pricelist-sync.service last run did not succeed (Result=$result)"; exit 1; }

# 3. The API unit is running and its health URL answers OK.
systemctl is-active --quiet shop-api.service || { echo "shop-api.service is not active"; exit 1; }
curl -fsS --max-time 3 http://127.0.0.1:8080/healthz 2>/dev/null | grep -qx OK \
  || { echo "the health URL does not answer OK"; exit 1; }
