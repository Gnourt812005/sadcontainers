#!/usr/bin/env bash
# SPOILER: verify live throughput, preserved jobs, restart recovery, and fixture integrity.
set -euo pipefail
# Bound the entire probe even if a service is unresponsive.
timeout 9 /usr/bin/python3 - <<'PYCODE' || { status=$?; if [[ $status == 124 ]]; then echo 'not solved: probe exceeded nine seconds'; fi; exit "$status"; }
import hashlib
import json
import os
from pathlib import Path
import pwd
import subprocess
import time
import urllib.request
import uuid
import redis


def require(condition, reason):
    if not condition:
        raise RuntimeError(reason)


def http(path, job=None):
    data = None if job is None else json.dumps(job).encode()
    request = urllib.request.Request("http://127.0.0.1:9371" + path,
        data=data, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(request, timeout=0.5) as response:
        return response.status, json.load(response)


def main():
    hashes = {'common.py': '8a15093768b4ffc96f89e88b921f89f8c79177ace892f5af1bde97e99ed8a8d7', 'api.py': '24b5b79ac5ba36256e877c70f4df87acd18acc1a9a7dcb66d3494dd774e0e534', 'worker.py': 'a346f556cd749b5b9dfdc3e37ebd9bd7524113c3648766a7660e780117478f2b', 'traffic.py': 'd5dd06a8d6501690e398be81259ebd9f7f31a7e4b3ac9123ed379b0f00a1258a'}
    for name, expected in hashes.items():
        require(hashlib.sha256((Path("/opt/docflow") / name).read_bytes()).hexdigest() == expected,
                "application or traffic source changed")
    for unit in ("docflow-redis", "docflow-api", "docflow-worker", "docflow-traffic"):
        subprocess.run(["systemctl", "is-active", "--quiet", unit], check=True, timeout=0.5)
    r = redis.Redis(username="admin", password="local-admin-46", decode_responses=True,
                    socket_connect_timeout=0.5, socket_timeout=0.5)
    try:
        redis.Redis(socket_connect_timeout=0.5, socket_timeout=0.5).ping()
    except redis.exceptions.AuthenticationError:
        pass
    else:
        raise RuntimeError("Redis must require authentication")
    seeds = {f"seed-{i:03d}": {"id": f"seed-{i:03d}", "text": f"archive packet {i:03d}"}
             for i in range(32)}
    accepted_before = r.hgetall("docflow:accepted")
    # Capture every accepted document before restarting: deleting the queue cannot hide it.
    expected = {key: json.loads(value) for key, value in accepted_before.items()}
    for key, job in seeds.items():
        require(expected.get(key) == job, "seeded document ledger is missing or changed")
    # Submit a fresh batch before restart as well as probing sustained traffic afterward.
    until = time.monotonic() + 2
    while True:
        _, metrics = http("/metrics")
        if metrics["pending"] < 24:
            break
        require(time.monotonic() < until, "pending backlog has not recovered")
        time.sleep(0.1)
    for i in range(3):
        job = {"id": "recovery-" + uuid.uuid4().hex,
               "text": "restart document " + uuid.uuid4().hex[:12]}
        status, reply = http("/jobs", job)
        require(status == 202 and reply == {"id": job["id"]}, "pre-restart submission failed")
        expected[job["id"]] = job
    subprocess.run(["systemctl", "restart", "docflow-worker"], check=True, timeout=2)
    pid = int(subprocess.check_output(["systemctl", "show", "-p", "MainPID", "--value",
                                      "docflow-worker"], timeout=0.5))
    require(pid > 0 and os.stat(f"/proc/{pid}").st_uid == pwd.getpwnam("docworker").pw_uid,
            "worker must run as docworker")
    # The healthy worker drains the seed burst immediately; allow startup/recovery time.
    until = time.monotonic() + 2
    while True:
        _, metrics = http("/metrics")
        if metrics["pending"] < 24:
            break
        require(time.monotonic() < until, "pending backlog has not recovered")
        time.sleep(0.1)
    for i in range(15):
        job = {"id": "probe-" + uuid.uuid4().hex,
               "text": f"Quarterly document {i}  " + uuid.uuid4().hex[:12]}
        status, reply = http("/jobs", job)
        require(status == 202 and reply == {"id": job["id"]}, "submission was rejected")
        expected[job["id"]] = job
        _, metrics = http("/metrics")
        require(metrics["limit"] == 24 and metrics["pending"] < 24,
                "pending backlog or overload threshold is incorrect")
        require(r.llen("docflow:pending") + r.llen("docflow:inflight") < 24,
                "Redis still has an excessive backlog")
        time.sleep(0.1)
    accepted_after = r.hgetall("docflow:accepted")
    require(all(accepted_after.get(key) == value for key, value in accepted_before.items()),
            "accepted document history was cleared or altered")
    live = [key for key in accepted_after if key.startswith("live-") and key not in accepted_before]
    require(len(live) >= 4, "continuous traffic is not submitting work")
    expected.update({key: json.loads(value) for key, value in accepted_after.items()})
    until = time.monotonic() + 2
    while True:
        missing = []
        for key, job in expected.items():
            path = Path("/var/lib/docflow/results") / (key + ".json")
            wanted = {"id": key, "text": job["text"].upper(), "words": len(job["text"].split())}
            if not path.is_file():
                missing.append(key)
            else:
                require(json.loads(path.read_text()) == wanted, "incorrect result for " + key)
        if not missing:
            break
        require(time.monotonic() < until, "accepted documents have no results: " + ", ".join(missing[:3]))
        time.sleep(0.1)

try:
    main()
except Exception as exc:
    print("not solved: " + str(exc).replace("\n", " "))
    raise SystemExit(1)
PYCODE
