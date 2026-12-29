#!/usr/bin/env bash
# SPOILER: publisher points at a missing vhost, lacks write on the exchange, and the queue is bound with an old key.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
broker="${LAB_PROJECT}_broker_1"
client="${LAB_PROJECT}_client_1"
ctl() { timeout 30 podman exec "$broker" rabbitmqctl -q "$@"; }

# Wait for the broker via its HTTP API. Do not poke it with the CLI while it is
# still booting: that early exec makes the broker's startup abort.
for _ in $(seq 1 90); do
  curl -sf --max-time 2 -u ops:ops-pass-4471 http://127.0.0.1:8781/api/overview >/dev/null 2>&1 && break
  sleep 1
done
curl -sf --max-time 2 -u ops:ops-pass-4471 http://127.0.0.1:8781/api/overview >/dev/null

# Real topology: vhost, two least-privilege accounts, durable exchange + queue.
ctl add_vhost shipping >/dev/null
ctl add_user publisher pub-pass-2208 >/dev/null
ctl add_user worker work-pass-9137 >/dev/null
ctl set_permissions -p shipping ops '.*' '.*' '.*'
ctl set_permissions -p shipping worker '^$' '^$' '^shipping\.work$'
# Fault 2: the publisher's write grant covers an exchange that is no longer used.
ctl set_permissions -p shipping publisher '^$' '^shipping\.legacy$' '^$'

# Fault 3: the queue is bound with the retired key; seed it with queued work.
timeout 60 podman exec -i "$client" python3 - <<'PY'
import json, pika
c = pika.BlockingConnection(pika.ConnectionParameters(
    "broker", virtual_host="shipping", credentials=pika.PlainCredentials("ops", "ops-pass-4471")))
ch = c.channel()
ch.exchange_declare("shipping.events", "direct", durable=True)
ch.queue_declare("shipping.work", durable=True)
ch.queue_bind("shipping.work", "shipping.events", "work.v1")
ch.confirm_delivery()
for i in range(1, 6):
    ch.basic_publish("shipping.events", "work.v1", json.dumps({"id": "seed-%d" % i}),
                     pika.BasicProperties(delivery_mode=2), mandatory=True)
c.close()
PY

# Fault 1 lives in the compose file so recreation keeps it.
sed -i 's/PUBLISHER_VHOST: shipping$/PUBLISHER_VHOST: shipping-retired/' compose.yaml
podman-compose -p "$LAB_PROJECT" up -d client >/dev/null 2>&1
timeout 5 podman exec "$client" printenv PUBLISHER_VHOST | grep -qx shipping-retired
