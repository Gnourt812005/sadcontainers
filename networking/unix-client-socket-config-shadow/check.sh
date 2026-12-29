#!/usr/bin/env bash
# SPOILER: require unchanged executables and fresh account-level responses across restart.
set -euo pipefail

# Bound the complete check, including systemd jobs and a potentially hung client.
if timeout 9 /usr/bin/python3 - <<'PY'
import hashlib
import json
from pathlib import Path
import secrets
import subprocess
import sys
import time

def fail(message):
    print(message)
    sys.exit(1)

def command(arguments, timeout=2):
    return subprocess.run(arguments, capture_output=True, text=True, timeout=timeout)

try:
    for filename, expected in {
        "/usr/local/bin/relay-diagnostic": "4f33e5cb1ed875702c9110095f9981e8d848292cd87c62686679fa73393fdfbe",
        "/usr/local/libexec/relay-backend": "dd2e4b4e9df5cc6a378cb6dac390d42c70b5d5931fc069f206330a2e7a43820c",
    }.items():
        if hashlib.sha256(Path(filename).read_bytes()).hexdigest() != expected:
            fail("the supplied client and backend must remain unchanged")

    def probe():
        deadline = time.monotonic() + 1.5
        while True:
            state = command(["systemctl", "show", "relay-backend.service", "-p", "MainPID", "--value"])
            pid = state.stdout.strip()
            identity_file = Path("/run/relay-backend/identity")
            if (pid.isdigit() and int(pid) > 0 and identity_file.is_file()
                    and identity_file.read_text().strip()
                    and Path("/run/relay-backend/control.sock").is_socket()):
                break
            if time.monotonic() >= deadline:
                fail("relay-backend.service is not ready")
            time.sleep(0.1)
        arguments = Path(f"/proc/{pid}/cmdline").read_bytes().split(b"\0")
        if b"/usr/local/libexec/relay-backend" not in arguments:
            fail("the backend service is not running the supplied backend")
        identity = Path("/run/relay-backend/identity").read_text().strip()
        challenge = secrets.token_hex(24)
        result = command(["runuser", "-u", "diagnostic", "--", "env", "-i", "PATH=/usr/bin:/bin",
                          "/usr/local/bin/relay-diagnostic", challenge])
        if result.returncode != 0:
            fail("the diagnostic account cannot complete the handshake")
        try:
            response = json.loads(result.stdout)
        except ValueError:
            fail("the client did not return valid JSON")
        if response != {"status": "ok", "challenge": challenge, "backend_id": identity} or not identity:
            fail("the response does not match the fresh challenge and current backend")
        return identity

    original = probe()
    if command(["systemctl", "restart", "relay-backend.service"], timeout=3).returncode:
        fail("the backend service cannot restart")
    current = probe()
    if current == original:
        fail("the backend identifier did not change after restart")
except (OSError, subprocess.TimeoutExpired, ValueError) as error:
    fail(f"handshake verification failed: {error}")
PY
then
    exit 0
else
    status=$?
    if [[ $status == 124 || $status == 137 ]]; then
        echo 'handshake verification timed out'
    fi
    exit 1
fi
