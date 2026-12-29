#!/usr/bin/env bash
# SPOILER: test persisted recovery, authenticated cache use, and unchanged code.
set -euo pipefail

/usr/bin/python3 - <<'PY'
import hashlib
import json
from pathlib import Path
import secrets
import signal
import subprocess
import time
import urllib.request

import redis


def require(condition, reason):
    if not condition:
        raise RuntimeError(reason)


def expired(signum, frame):
    raise RuntimeError("cache recovery check exceeded nine seconds")


def unchanged():
    require(
        hashlib.sha256(Path("/opt/metrics-api/server.py").read_bytes()).hexdigest()
        == "df7ff4dd2cf12ca8ce40aa1ba681b3c552cd47036669759532e751dcbac3717e",
        "application source changed",
    )


def request():
    start = time.monotonic()
    with opener.open("http://127.0.0.1:8369/metrics", timeout=1.8) as response:
        result = json.load(response)
    return result, time.monotonic() - start


signal.signal(signal.SIGALRM, expired)
signal.alarm(9)
# Ignore proxy environment variables when checking the loopback listener.
opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
try:
    unchanged()
    # Runtime ACL edits and stale processes must survive a real restart.
    subprocess.run(
        ["systemctl", "restart", "redis-server.service", "metrics-api.service"],
        check=True, timeout=3, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    for unit in ("redis-server.service", "metrics-api.service"):
        subprocess.run(
            ["systemctl", "is-active", "--quiet", unit], check=True, timeout=0.5,
        )
    pid = int(subprocess.check_output(
        ["systemctl", "show", "--property=MainPID", "--value", "metrics-api.service"],
        timeout=0.5,
    ))
    proc = Path(f"/proc/{pid}")
    # Poll startup; the first successful request may populate an empty cache.
    deadline = time.monotonic() + 2.5
    while True:
        try:
            warm, _ = request()
            break
        except (OSError, urllib.error.URLError):
            if time.monotonic() >= deadline:
                raise RuntimeError("metrics API did not become ready")
            time.sleep(0.1)

    # Container root lacks CAP_SYS_PTRACE. Read ptrace-protected proc files as
    # the service's own UID instead; fd symlinks have the same restriction.
    owner = proc.stat()
    snapshot = json.loads(subprocess.check_output(
        ["/usr/bin/python3", "-c", '''
import json
import os
from pathlib import Path
import sys

proc = Path("/proc") / sys.argv[1]
owned = []
for fd in (proc / "fd").iterdir():
    try:
        owned.append(os.readlink(fd))
    except FileNotFoundError:
        pass
print(json.dumps({
    "cmdline": (proc / "cmdline").read_bytes().decode().split("\\0"),
    "environ": (proc / "environ").read_bytes().decode().split("\\0"),
    "owned": owned,
}))
''', str(pid)],
        user=owner.st_uid, group=owner.st_gid, extra_groups=[], timeout=1,
    ))
    require("/opt/metrics-api/server.py" in snapshot["cmdline"],
            "metrics-api is not running the supplied application")
    env = dict(item.split("=", 1) for item in snapshot["environ"]
               if "=" in item)
    require(env["CACHE_HOST"] == "127.0.0.1" and env["CACHE_PORT"] == "6379",
            "the application must use the local Redis service")
    credentials = dict(host="127.0.0.1", port=6379, decode_responses=True,
                       socket_connect_timeout=0.2, socket_timeout=0.2)
    for auth in ({}, {"username": env["CACHE_USERNAME"], "password": secrets.token_hex(24)}):
        try:
            redis.Redis(**credentials, **auth).ping()
        except redis.AuthenticationError:
            pass
        else:
            raise RuntimeError("Redis must reject unauthenticated and incorrect-password access")
    cache = redis.Redis(**credentials, username=env["CACHE_USERNAME"], password=env["CACHE_PASSWORD"])
    require(warm["cache"] in ("hit", "miss"), "metrics response has no cache status")
    stored = cache.get("metrics:summary")
    require(stored is not None and json.loads(stored) == warm["metrics"],
            "the application did not populate the Redis cache")

    # Confirm that the service process owns the HTTP listener.
    inodes = {line.split()[9] for line in Path("/proc/net/tcp").read_text().splitlines()[1:]
              if line.split()[1] == f"0100007F:{8369:04X}" and line.split()[3] == "0A"}
    owned = set(snapshot["owned"])
    require(any(f"socket:[{inode}]" in owned for inode in inodes),
            "metrics-api does not own the HTTP listener")

    # Fresh values prove real cache reads, not a hardcoded hit flag or stale data.
    for number in range(1, 13):
        expected = {"samples": secrets.randbelow(1000000), "total": secrets.randbits(48)}
        cache.set("metrics:summary", json.dumps(expected), ex=300)
        result, elapsed = request()
        require(result.get("cache") == "hit" and result.get("metrics") == expected,
                f"request {number} did not return the current cached metrics")
        require(elapsed < 0.750, f"request {number} took {elapsed:.3f}s (limit 0.750s)")
    unchanged()
except Exception as exc:
    print("FAIL: " + " ".join(str(exc).splitlines()))
    raise SystemExit(1)
print("cache hits are fast and survive service restarts; authentication is enforced")
PY
