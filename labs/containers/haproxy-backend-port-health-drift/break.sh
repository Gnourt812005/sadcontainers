#!/usr/bin/env bash
# SPOILER: configure the proxy with stale backend ports and a retired probe path.
set -euo pipefail
podman exec -i "${LAB_PROJECT}_proxy_1" bash -c 'cat > /etc/haproxy/lab.cfg.tmp && mv /etc/haproxy/lab.cfg.tmp /etc/haproxy/lab.cfg' <<'CONF'
global
    log stdout format raw local0
defaults
    mode http
    timeout connect 1s
    timeout client 5s
    timeout server 5s
frontend public
    bind :8586
    default_backend web
backend web
    balance roundrobin
    option httpchk GET /legacy-health
    http-check expect status 200
    default-server inter 500ms fall 2 rise 2
    server web-a web-a:18080 check
    server web-b web-b:18081 check
CONF
