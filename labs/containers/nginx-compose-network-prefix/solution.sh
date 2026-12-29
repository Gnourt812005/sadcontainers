#!/usr/bin/env bash
# SPOILER: persist the shared network and strip the pricing prefix before proxying.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"

sed -i 's/networks: \[edge\]/networks: [edge, services]/' compose.yaml
sed -i '/set \$pricing pricing:8080;/a\            rewrite ^/pricing/(.*)$ /$1 break;' gateway.conf
podman-compose -p "$LAB_PROJECT" up -d --no-deps --force-recreate gateway
