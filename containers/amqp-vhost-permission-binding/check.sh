#!/usr/bin/env bash
# SPOILER: end-to-end publish/consume via the real exchange, least-privilege accounts, seeds kept, broker restart survived.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
fail() { echo "$*"; exit 1; }
broker="${LAB_PROJECT}_broker_1"
client="${LAB_PROJECT}_client_1"
cx() { timeout 20 podman exec "$client" "$@"; }
bx() { timeout 20 podman exec "$broker" "$@"; }

[[ $(podman inspect -f '{{.State.Running}}' "$broker" 2>/dev/null) == true ]] || fail 'The broker container is not running.'
[[ $(podman inspect -f '{{.State.Running}}' "$client" 2>/dev/null) == true ]] || fail 'The client container is not running.'

# The programs must be the originals.
sums=$(cx sha256sum /app/publisher.py /app/consumer.py | awk '{print $1}' | tr '\n' ' ')
[[ $sums == "0559b0d228e17d46d0b9423732866d6d58e71cca269a7e93c0c172666b6c8a8b 64f92d71894f9879df6b47b19948e8d8e689fb0f8da63117ae67eebfbdd78d0a " ]] \
  || fail 'The client programs were modified.'

# Same exchange, queue and accounts as intended (no bypass via the default exchange or guest).
env_of() { cx printenv "$1" 2>/dev/null || true; }
[[ $(env_of EXCHANGE) == shipping.events ]] || fail 'The publisher must use exchange shipping.events.'
[[ $(env_of QUEUE) == shipping.work ]] || fail 'The consumer must read queue shipping.work.'
[[ $(env_of PUBLISHER_USER) == publisher && $(env_of CONSUMER_USER) == worker ]] || fail 'The client accounts were changed.'
[[ $(env_of PUBLISHER_VHOST) == shipping && $(env_of CONSUMER_VHOST) == shipping ]] || fail 'The programs must use virtual host shipping.'
bx rabbitmqctl -q authenticate_user publisher "$(env_of PUBLISHER_PASSWORD)" >/dev/null 2>&1 \
  && bx rabbitmqctl -q authenticate_user worker "$(env_of CONSUMER_PASSWORD)" >/dev/null 2>&1 \
  || fail 'Account passwords no longer match the client configuration.'

# Least privilege: no tags, narrow permissions, nobody else in the vhost.
tags=$(bx rabbitmqctl -q list_users | awk -F'\t' '$1=="publisher"||$1=="worker"{print $2}' | tr -d '[] \n')
[[ -z $tags ]] || fail 'The application accounts must not carry administrative tags.'
perms=$(bx rabbitmqctl -q list_permissions -p shipping) || fail 'Cannot read permissions.'
pub=$(awk -F'\t' '$1=="publisher"' <<<"$perms")
[[ -n $pub ]] || fail 'The publisher has no permissions on the shipping vhost.'
if ! timeout 20 podman exec -i "$client" python3 - "$pub" 2>/dev/null <<'PY'
import re, sys
_, conf, write, read = sys.argv[1].split("\t")
def hit(rx, name): return re.search(rx, name) is not None
assert hit(write, "shipping.events"), "no write on exchange"
assert not hit(write, "zz-probe") and not hit(write, "shipping.work"), "write too broad"
assert not hit(conf, "zz-probe") and not hit(conf, "shipping.events"), "configure too broad"
assert not hit(read, "shipping.work") and not hit(read, "zz-probe"), "read too broad"
PY
then fail 'The publisher must be able to write to shipping.events, and only that.'; fi
users=$(awk -F'\t' 'NR>1{print $1}' <<<"$perms" | sort | tr '\n' ' ')
[[ $users == "ops publisher worker " ]] || fail 'Unexpected accounts have access to the vhost.'

# Seeded messages: still queued, or already consumed (recorded by the consumer).
queued=$(timeout 10 curl -sf -u ops:ops-pass-4471 -H 'content-type: application/json' \
  -d '{"count":500,"ackmode":"ack_requeue_true","encoding":"auto"}' \
  http://127.0.0.1:8781/api/queues/shipping/shipping.work/get 2>/dev/null) || fail 'Queue shipping.work is missing from vhost shipping.'
seen=$( { cx cat /var/lib/client/received.log 2>/dev/null || true; echo "$queued"; } )
for i in 1 2 3 4 5; do
  grep -q "seed-$i\\b" <<<"$seen" || fail 'Messages that were already queued have been lost.'
done

run_batch() { # id count
  local out
  out=$(cx env BATCH="$1" COUNT="$2" python3 /app/publisher.py 2>&1) || { echo "$out"; fail 'The publisher failed.'; }
}
drain() { cx env IDLE=2 python3 /app/consumer.py 2>/dev/null; }
expect_once() { # id count output
  local i n
  for ((i = 1; i <= $2; i++)); do
    n=$(grep -cx -- "$1-$i" <<<"$3" || true)
    [[ $n == 1 ]] || fail "Message $1-$i was received $n times instead of once."
  done
}
tag="chk$(date +%s)$RANDOM"

# Batch A: published and consumed now.
run_batch "$tag-a" 6
out=$(drain) || fail 'The consumer failed.'
expect_once "$tag-a" 6 "$out"

# Batch B: must survive a broker restart.
run_batch "$tag-b" 6
timeout 60 podman restart -t 5 "$broker" >/dev/null || fail 'The broker could not be restarted.'
out=
for _ in $(seq 1 40); do
  if curl -sf --max-time 2 -u ops:ops-pass-4471 http://127.0.0.1:8781/api/overview >/dev/null 2>&1 && out=$(drain) && [[ -n $out ]]; then break; fi
  sleep 1
done
expect_once "$tag-b" 6 "$out"
echo "ok"
