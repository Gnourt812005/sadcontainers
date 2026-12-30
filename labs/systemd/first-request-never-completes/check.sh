#!/usr/bin/env bash
# SPOILER: two cold activations must share PID 1's listener with the unchanged app.
set -euo pipefail

rc=0
timeout 9s python3 - <<'PY' || rc=$?
import hashlib
import http.client
import json
import os
from pathlib import Path
import secrets
import subprocess
import time

APP = "/usr/local/libexec/meridian-report.py"
SERVICE = "meridian-report.service"
SOCKET = "meridian-report.socket"


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def systemctl(*args):
    return subprocess.run(["systemctl", *args], capture_output=True, text=True, timeout=1.5)


def active(unit):
    return systemctl("is-active", "--quiet", unit).returncode == 0


def listeners():
    result = set()
    for path in ("/proc/net/tcp", "/proc/net/tcp6"):
        if Path(path).exists():
            with open(path) as table:
                result.update(row[9] for line in table if len(row := line.split()) > 9
                              and row[1].endswith(":22BB") and row[3] == "0A")
    return result


def socket_fds(pid):
    links = set()
    for fd in Path(f"/proc/{pid}/fd").iterdir():
        try:
            links.add(os.readlink(fd))
        except FileNotFoundError:
            pass
    return links


try:
    require(hashlib.sha256(Path(APP).read_bytes()).hexdigest() ==
            "49b3cf602b138613f1a1e86afbf3292c6827c4e104041f41aa0698be921ed7c4",
            "The report application must remain unchanged.")
    for cycle in range(2):
        require(active(SOCKET), "The report socket must be active.")
        require(systemctl("stop", SERVICE).returncode == 0, "The report service could not stop.")
        require(not active(SERVICE), "The report service must stop before a cold request.")
        owned = {f"socket:[{inode}]" for inode in listeners()} & socket_fds(1)
        require(owned, "Systemd must own the listener at 127.0.0.1:8891.")

        token = secrets.token_hex(16)
        started = time.monotonic()
        client = http.client.HTTPConnection("127.0.0.1", 8891, timeout=3)
        try:
            client.request("GET", "/?probe=" + token)
            response = client.getresponse()
            status, body = response.status, response.read(4096)
        finally:
            client.close()
        require(time.monotonic() - started < 3, "A cold report took three seconds or more.")
        data = json.loads(body)
        require(status == 200 and data.get("report") == "ready" and data.get("probe") == token,
                "The documented endpoint must return a fresh report.")
        require(data.get("port") == 8891, "The app must serve the documented port directly.")
        pid = data.get("pid")
        require(type(pid) is int and pid > 1, "The response must identify the report process.")
        require(active(SERVICE) and active(SOCKET), "The request must activate the report service.")
        group = systemctl("show", "--value", "-p", "ControlGroup", SERVICE).stdout.strip()
        memberships = Path(f"/proc/{pid}/cgroup").read_text().splitlines()
        require(group and any(line.split(":", 2)[2] == group or
                              line.split(":", 2)[2].startswith(group + "/")
                              for line in memberships), "The report must come from the report service.")
        require(APP.encode() in Path(f"/proc/{pid}/cmdline").read_bytes(),
                "The service must run the supplied report app.")
        require(owned & socket_fds(pid) & socket_fds(1) &
                {f"socket:[{inode}]" for inode in listeners()},
                "The report app must use systemd's listener directly.")
    print("Two cold requests returned fresh reports through systemd's listener.")
except (OSError, ValueError, RuntimeError, subprocess.SubprocessError, http.client.HTTPException) as error:
    print(str(error))
    raise SystemExit(1)
PY
if [[ $rc == 124 ]]; then echo 'The report did not complete both cold activations.'; fi
exit "$rc"
