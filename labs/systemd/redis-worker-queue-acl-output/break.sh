#!/usr/bin/env bash
# SPOILER: queue drift, missing BLMOVE permission, and stale output ownership.
set -euo pipefail

for account in docapi docworker docretired; do
    id "$account" >/dev/null 2>&1 || useradd --system --no-create-home --shell /usr/sbin/nologin "$account"
done
install -d -m 755 /opt/docflow /etc/docflow /var/lib/docflow
install -d -m 750 -o redis -g redis /var/lib/docflow/redis
install -d -m 750 -o docretired -g docretired /var/lib/docflow/results
cat > /opt/docflow/common.py <<'PYCODE'
import redis


def connection(role):
    passwords = {"api": "submit-82", "worker": "process-39"}
    return redis.Redis(host="127.0.0.1", port=6379, username=role,
                       password=passwords[role], decode_responses=True,
                       socket_connect_timeout=0.5, socket_timeout=2)


def result(job):
    return {"id": job["id"], "text": job["text"].upper(),
            "words": len(job["text"].split())}
PYCODE
cat > /opt/docflow/api.py <<'PYCODE'
import json
import re
from common import connection

r = connection("api")
LIMIT = 24


def application(environ, start_response):
    def reply(status, obj):
        data = json.dumps(obj).encode()
        start_response(status, [("Content-Type", "application/json"),
                                ("Content-Length", str(len(data)))])
        return [data]
    try:
        pending = r.llen("docflow:pending") + r.llen("docflow:inflight")
        if environ["PATH_INFO"] == "/metrics":
            return reply("200 OK", {"pending": pending, "limit": LIMIT})
        if environ["PATH_INFO"] != "/jobs" or environ["REQUEST_METHOD"] != "POST":
            return reply("404 Not Found", {"error": "unknown endpoint"})
        if pending >= LIMIT:
            return reply("503 Service Unavailable", {"error": "backlog full"})
        length = int(environ.get("CONTENT_LENGTH") or 0)
        if not 0 < length <= 2048:
            return reply("400 Bad Request", {"error": "invalid body length"})
        job = json.loads(environ["wsgi.input"].read(length))
        if (not isinstance(job, dict) or set(job) != {"id", "text"}
                or not isinstance(job["id"], str)
                or not re.fullmatch(r"[A-Za-z0-9-]{1,80}", job["id"])
                or not isinstance(job["text"], str) or len(job["text"]) > 512):
            return reply("400 Bad Request", {"error": "invalid document"})
        if r.hexists("docflow:accepted", job["id"]):
            return reply("409 Conflict", {"error": "duplicate identifier"})
        payload = json.dumps(job, sort_keys=True)
        with r.pipeline() as pipe:
            pipe.hset("docflow:accepted", job["id"], payload)
            pipe.lpush("docflow:pending", payload)
            pipe.execute()
        return reply("202 Accepted", {"id": job["id"]})
    except (ValueError, TypeError, KeyError):
        return reply("400 Bad Request", {"error": "invalid document"})
    except Exception:
        return reply("503 Service Unavailable", {"error": "backend unavailable"})
PYCODE
cat > /opt/docflow/worker.py <<'PYCODE'
import json
import logging
import os
from pathlib import Path
import time
from common import connection, result

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s")
r = connection("worker")
queue = os.environ.get("DOC_QUEUE", "docflow:pending")
output = Path("/var/lib/docflow/results")
while True:
    try:
        # A claimed job stays recoverable until its atomic output is published.
        payload = r.lindex("docflow:inflight", 0)
        if payload is None:
            payload = r.execute_command("BLMOVE", queue, "docflow:inflight",
                                        "RIGHT", "LEFT", 1)
        if payload is None:
            continue
        job = json.loads(payload)
        temp = output / (job["id"] + ".tmp")
        temp.write_text(json.dumps(result(job), sort_keys=True) + "\n")
        temp.replace(output / (job["id"] + ".json"))
        r.lrem("docflow:inflight", 1, payload)
        logging.info("completed document %s", job["id"])
    except Exception as exc:
        logging.warning("processing retry: %s", exc)
        time.sleep(0.2)
PYCODE
cat > /opt/docflow/traffic.py <<'PYCODE'
import json
import logging
import time
import urllib.request
import uuid

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s")
while True:
    job = {"id": "live-" + uuid.uuid4().hex,
           "text": "scheduled dispatch " + uuid.uuid4().hex[:10]}
    request = urllib.request.Request("http://127.0.0.1:9371/jobs",
        data=json.dumps(job).encode(), headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(request, timeout=0.5) as response:
            logging.info("submission %s status=%s", job["id"], response.status)
    except Exception as exc:
        logging.warning("submission deferred: %s", exc)
    time.sleep(0.25)
PYCODE
cat > /etc/docflow/users.acl <<'ACL'
user default off
user admin on >local-admin-46 ~* &* +@all
user api on >submit-82 ~docflow:* +@connection +llen +hexists +hset +lpush +multi +exec
user worker on >process-39 ~docflow:* +@connection +lindex +lrem +blmove -blmove
ACL
chown root:redis /etc/docflow/users.acl
chmod 640 /etc/docflow/users.acl
cat > /etc/docflow/redis.conf <<'CONF'
bind 127.0.0.1
port 6379
protected-mode yes
daemonize no
logfile ""
dir /var/lib/docflow/redis
appendonly yes
appendfsync everysec
aclfile /etc/docflow/users.acl
CONF
cat > /etc/systemd/system/docflow-redis.service <<'UNIT'
[Unit]
Description=Document queue datastore
[Service]
User=redis
Group=redis
ExecStart=/usr/bin/redis-server /etc/docflow/redis.conf
Restart=on-failure
[Install]
WantedBy=multi-user.target
UNIT
cat > /etc/systemd/system/docflow-api.service <<'UNIT'
[Unit]
Description=Document submission API
After=docflow-redis.service
Requires=docflow-redis.service
[Service]
User=docapi
Group=docapi
WorkingDirectory=/opt/docflow
Environment=PYTHONDONTWRITEBYTECODE=1
ExecStart=/usr/bin/gunicorn --workers 1 --bind 127.0.0.1:9371 --access-logfile - api:application
Restart=always
[Install]
WantedBy=multi-user.target
UNIT
cat > /etc/systemd/system/docflow-worker.service <<'UNIT'
[Unit]
Description=Document processing worker
After=docflow-redis.service
Requires=docflow-redis.service
[Service]
User=docworker
Group=docworker
Environment=DOC_QUEUE=docflow:pending
Environment=PYTHONDONTWRITEBYTECODE=1
WorkingDirectory=/opt/docflow
ExecStart=/usr/bin/python3 -u /opt/docflow/worker.py
Restart=always
[Install]
WantedBy=multi-user.target
UNIT
install -d /etc/systemd/system/docflow-worker.service.d
cat > /etc/systemd/system/docflow-worker.service.d/queue.conf <<'CONF'
[Service]
Environment=DOC_QUEUE=docflow:retired
CONF
cat > /etc/systemd/system/docflow-traffic.service <<'UNIT'
[Unit]
Description=Scheduled document submissions
After=docflow-api.service
Requires=docflow-api.service
[Service]
User=docapi
Group=docapi
ExecStart=/usr/bin/python3 -u /opt/docflow/traffic.py
Restart=always
[Install]
WantedBy=multi-user.target
UNIT
# The distro daemon must not compete for the application's private listener.
systemctl disable --now redis-server.service >/dev/null 2>&1 || true
systemctl daemon-reload
systemctl enable --now docflow-redis.service >/dev/null
for attempt in {1..20}; do
    if REDISCLI_AUTH=local-admin-46 redis-cli --user admin ping 2>/dev/null | grep -qx PONG; then break; fi
    sleep 0.05
done
/usr/bin/python3 - <<'PYCODE'
import json
from pathlib import Path
import redis
r = redis.Redis(username="admin", password="local-admin-46", decode_responses=True)
jobs = [{"id": f"seed-{i:03d}", "text": f"archive packet {i:03d}"} for i in range(32)]
Path("/opt/docflow/seed-jobs.json").write_text(json.dumps(jobs, indent=2) + "\n")
with r.pipeline() as pipe:
    for job in jobs:
        payload = json.dumps(job, sort_keys=True)
        pipe.hset("docflow:accepted", job["id"], payload)
        pipe.lpush("docflow:pending", payload)
    pipe.execute()
PYCODE
systemctl enable --now docflow-api.service docflow-worker.service docflow-traffic.service >/dev/null
# Return only after the API is answering with the seeded backlog in place.
for attempt in {1..20}; do
    if curl -fsS --max-time 0.2 http://127.0.0.1:9371/metrics >/dev/null; then exit 0; fi
    sleep 0.05
done
echo 'document API did not become ready' >&2
exit 1
