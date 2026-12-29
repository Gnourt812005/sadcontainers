#!/usr/bin/env bash
# SPOILER: verify routing with neither backend ready, then each backend separately.
set -u
fail() { echo "$1"; exit 1; }
cleanup() { printf 'down\n' > /var/lib/harbor/amber.ready; printf 'down\n' > /var/lib/harbor/blue.ready; }
trap cleanup EXIT
sha256sum -c --status /var/lib/harbor/manifest.sha256 || fail 'backend program or configuration changed'
for unit in harbor-backend@amber harbor-backend@blue; do
  systemctl is-active --quiet "$unit" || fail 'a backend is not running'
done
cleanup
systemctl restart harbor-gateway || fail 'gateway could not restart'
# Wait for Envoy to complete active health checks before evaluating routing.
for i in {1..20}; do
  stats=$(curl --noproxy '*' -fsS --max-time 0.2 http://127.0.0.1:19901/clusters 2>/dev/null || true)
  [[ $(grep -c 'health_flags::/failed_active_hc' <<<"$stats") -eq 2 ]] && break
  sleep 0.2
done
[[ $(grep -c 'health_flags::/failed_active_hc' <<<"$stats") -eq 2 ]] || fail 'backends did not become unhealthy'
a=$(cat /var/lib/harbor/amber.requests); b=$(cat /var/lib/harbor/blue.requests)
for i in {1..4}; do
  code=$(curl --noproxy '*' -sS -o /dev/null -w '%{http_code}' --max-time 0.5 http://127.0.0.1:8643/ 2>/dev/null || true)
  [[ $code == 503 ]] || fail 'gateway does not reject traffic when both backends are unready'
done
[[ $(cat /var/lib/harbor/amber.requests) == "$a" && $(cat /var/lib/harbor/blue.requests) == "$b" ]] || fail 'unready backend received a request'
for ready in amber blue; do
  other=amber; [[ $ready == amber ]] && other=blue
  echo ready > "/var/lib/harbor/$ready.ready"
  # Wait for the selected host to pass its active health check.
  port=19081; [[ $ready == blue ]] && port=19082
  for i in {1..15}; do
    stats=$(curl --noproxy '*' -fsS --max-time 0.2 http://127.0.0.1:19901/clusters 2>/dev/null || true)
    grep -q "127.0.0.1:$port::health_flags::healthy" <<<"$stats" && break
    sleep 0.2
  done
  grep -q "127.0.0.1:$port::health_flags::healthy" <<<"$stats" || fail 'ready backend did not become healthy'
  before=$(cat "/var/lib/harbor/$other.requests")
  ready_before=$(cat "/var/lib/harbor/$ready.requests")
  for i in {1..4}; do
    body=$(curl --noproxy '*' -fsS --max-time 0.5 http://127.0.0.1:8643/ 2>/dev/null) || fail 'gateway did not recover'
    [[ $body == "$ready" ]] || fail 'gateway routed to the wrong backend'
  done
  [[ $(cat "/var/lib/harbor/$ready.requests") -eq $((ready_before + 4)) ]] || fail 'ready backend did not receive all requests'
  [[ $(cat "/var/lib/harbor/$other.requests") == "$before" ]] || fail 'unready backend received a request'
  echo down > "/var/lib/harbor/$ready.ready"
  for i in {1..15}; do
    stats=$(curl --noproxy '*' -fsS --max-time 0.2 http://127.0.0.1:19901/clusters 2>/dev/null || true)
    grep -q "127.0.0.1:$port::health_flags::/failed_active_hc" <<<"$stats" && break
    sleep 0.2
  done
  grep -q "127.0.0.1:$port::health_flags::/failed_active_hc" <<<"$stats" || fail 'backend did not become unhealthy again'
done
echo 'gateway routes only to ready backends'
