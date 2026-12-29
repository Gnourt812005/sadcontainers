#!/usr/bin/env bash
# SPOILER: the reference fix. Runs as root inside the lab via stdin.
set -euo pipefail

# 1. The sync job creates its feed directory (every timer run, so it survives cleanups).
# 2. It asks the mirror for the name the mirror really serves.
cat > /usr/local/bin/pricelist-sync <<'SH'
#!/usr/bin/env bash
# Fetches the price list from the FTP mirror into the shop's feed directory.
set -euo pipefail
feed_dir=/var/lib/shop/feed
mkdir -p "$feed_dir"
curl --fail --silent --show-error --max-time 20 \
  -o "$feed_dir/prices.csv" \
  ftp://127.0.0.1:2121/prices_latest.csv
SH

systemctl start pricelist-sync.service
systemctl restart shop-api.service
