#!/usr/bin/env bash
# SPOILER: recreate the gateway, then require JSON and evidence from both upstreams.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
fail() { echo "$*"; exit 1; }
deadline=$((SECONDS + 9))
budget() {
    local remaining=$((deadline - SECONDS))
    (( remaining > 0 )) || return 1
    timeout "${remaining}s" "$@"
}

# Manual network attachments and edits inside the container must survive compose.
budget podman-compose -p "$LAB_PROJECT" up -d --no-deps --force-recreate gateway \
    >/dev/null 2>&1 || fail 'The gateway could not be recreated from the saved stack.'

token="probe-$(date +%s%N)-$$-$RANDOM"
catalog_expected='{"items":[{"sku":"field-kit","stock":18}],"probe":"'"$token"'"}'
pricing_expected='{"sku":"field-kit","currency":"USD","amount":37,"probe":"'"$token"'"}'
ready=false
# Poll promptly after recreation, sharing one deadline across every operation.
while (( SECONDS < deadline )); do
    if landing=$(budget curl --noproxy '*' -fsS --max-time 1 http://127.0.0.1:8527/ 2>/dev/null) \
        && [[ $landing == 'Field supply gateway' ]] \
        && catalog=$(budget curl --noproxy '*' -fsS --max-time 1 "http://127.0.0.1:8527/catalog/items?probe=$token" 2>/dev/null) \
        && [[ $catalog == "$catalog_expected" ]] \
        && pricing=$(budget curl --noproxy '*' -fsS --max-time 1 "http://127.0.0.1:8527/pricing/current?probe=$token" 2>/dev/null) \
        && [[ $pricing == "$pricing_expected" ]]; then
        ready=true
        break
    fi
    sleep 0.2
done
[[ $ready == true ]] || fail 'The gateway must serve its landing page and both upstream JSON responses on port 8527.'

# A static response or a replacement server cannot supply these backend receipts.
catalog_log=$(budget podman exec "${LAB_PROJECT}_catalog_1" cat /tmp/requests.log 2>/dev/null) \
    || fail 'The catalog service could not confirm the request.'
pricing_log=$(budget podman exec "${LAB_PROJECT}_pricing_1" cat /tmp/requests.log 2>/dev/null) \
    || fail 'The pricing service could not confirm the request.'
[[ $catalog_log == *"GET /catalog/items?probe=$token HTTP/1."* ]] \
    || fail 'The catalog request did not reach the catalog backend.'
[[ $pricing_log == *"GET /current?probe=$token HTTP/1."* ]] \
    || fail 'The pricing request did not reach the expected backend path.'
