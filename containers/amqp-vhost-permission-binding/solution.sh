#!/usr/bin/env bash
# SPOILER: fix the vhost in compose, grant write on the live exchange, bind the queue with the current key.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
broker="${LAB_PROJECT}_broker_1"
api=http://127.0.0.1:8781/api

# 1. Point the publisher at the real vhost, and recreate the client.
sed -i 's/PUBLISHER_VHOST: shipping-retired$/PUBLISHER_VHOST: shipping/' compose.yaml
podman-compose -p "$LAB_PROJECT" up -d client >/dev/null 2>&1

# 2. Least privilege: write to exactly the live exchange.
podman exec "$broker" rabbitmqctl -q set_permissions -p shipping publisher '^$' '^shipping\.events$' '^$'

# 3. Bind with the key the publisher uses; drop the retired binding.
curl -sf -u ops:ops-pass-4471 -H 'content-type: application/json' \
  -d '{"routing_key":"work.v2"}' "$api/bindings/shipping/e/shipping.events/q/shipping.work" >/dev/null
curl -sf -u ops:ops-pass-4471 -X DELETE \
  "$api/bindings/shipping/e/shipping.events/q/shipping.work/work.v1" >/dev/null
