#!/usr/bin/env bash
# SPOILER: an obsolete cache identity hides a second, persistent ACL problem.
set -euo pipefail

id metrics-api >/dev/null 2>&1 || useradd --system --no-create-home --shell /usr/sbin/nologin metrics-api
install -d -m 755 /opt/metrics-api
install -d -m 750 -o redis -g redis /var/lib/redis

cat > /etc/redis/redis.conf <<'CONF'
bind 127.0.0.1
protected-mode yes
port 6379
daemonize no
supervised systemd
pidfile /run/redis/redis-server.pid
logfile ""
dir /var/lib/redis
aclfile /etc/redis/users.acl
save ""
appendonly no
CONF
cat > /etc/redis/users.acl <<'ACL'
user default off
user cache-operator on >HarborOps-48-cobalt ~* &* +@all
user metrics-api on >Metrics-72-cedar ~reports:* +get +set +ping
ACL
chown root:redis /etc/redis/redis.conf /etc/redis/users.acl
chmod 640 /etc/redis/redis.conf /etc/redis/users.acl

cat > /etc/default/metrics-api <<'ENV'
CACHE_HOST=127.0.0.1
CACHE_PORT=6379
CACHE_USERNAME=metrics-v1
CACHE_PASSWORD=Metrics-72-cedar
ENV
chmod 600 /etc/default/metrics-api

cat > /opt/metrics-api/server.py <<'PY'
import json
import logging
import os
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import redis

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s")
cache = redis.Redis(
    host=os.environ["CACHE_HOST"], port=int(os.environ["CACHE_PORT"]),
    username=os.environ["CACHE_USERNAME"], password=os.environ["CACHE_PASSWORD"],
    decode_responses=True, socket_connect_timeout=0.2, socket_timeout=0.2,
)
KEY = "metrics:summary"


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != "/metrics":
            self.send_error(404)
            return
        value = None
        try:
            value = cache.get(KEY)
        except redis.RedisError as exc:
            logging.warning("cache read failed: %s", exc)
        status = "hit" if value is not None else "miss"
        if value is None:
            time.sleep(1.1)
            value = json.dumps({"samples": 240, "total": 18720})
            try:
                cache.set(KEY, value, ex=300)
            except redis.RedisError as exc:
                logging.warning("cache write failed: %s", exc)
        body = json.dumps({"cache": status, "metrics": json.loads(value)}).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


ThreadingHTTPServer(("127.0.0.1", 8369), Handler).serve_forever()
PY
chmod 644 /opt/metrics-api/server.py

cat > /etc/systemd/system/metrics-api.service <<'UNIT'
[Unit]
Description=Metrics summary API
After=redis-server.service
Wants=redis-server.service

[Service]
Type=simple
User=metrics-api
EnvironmentFile=/etc/default/metrics-api
ExecStart=/usr/bin/python3 /opt/metrics-api/server.py
Restart=on-failure
RestartSec=0.2

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable redis-server.service metrics-api.service >/dev/null
systemctl restart redis-server.service metrics-api.service
# Wait for the listener without spending time on the slow endpoint.
for _ in {1..20}; do
    if curl --silent --output /dev/null --max-time 0.1 http://127.0.0.1:8369/; then
        exit 0
    fi
    sleep 0.1
done
echo 'metrics API did not start' >&2
exit 1
