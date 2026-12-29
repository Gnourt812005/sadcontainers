#!/usr/bin/env bash
# SPOILER: creates a client configuration override and three backend access faults.
set -euo pipefail

groupadd --system relay-access
useradd --system --create-home --shell /bin/bash diagnostic
install -d /usr/local/libexec /usr/local/share/relay /etc/relay/client.d

cat > /usr/local/bin/relay-diagnostic <<'CLIENT'
#!/usr/bin/python3
import configparser
import glob
import json
import socket
import sys

def main():
    if len(sys.argv) != 2:
        raise ValueError("usage: relay-diagnostic CHALLENGE")
    config = configparser.ConfigParser(interpolation=None)
    config.read(["/etc/relay/client.ini"] + sorted(glob.glob("/etc/relay/client.d/*.conf")))
    request = {"version": config.getint("client", "protocol"), "challenge": sys.argv[1]}
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as connection:
        connection.settimeout(1)
        connection.connect(config.get("client", "socket"))
        connection.sendall((json.dumps(request) + "\n").encode())
        with connection.makefile("rb") as stream:
            response = json.loads(stream.readline(8192))
    if response.get("status") != "ok":
        raise ValueError(response.get("error", "handshake rejected"))
    print(json.dumps(response))

try:
    main()
except (OSError, ValueError, KeyError, configparser.Error) as error:
    print(f"relay-diagnostic: {error}", file=sys.stderr)
    sys.exit(1)
CLIENT

cat > /usr/local/libexec/relay-backend <<'BACKEND'
#!/usr/bin/python3
import json
import os
import socket
import uuid

socket_path = "/run/relay-backend/control.sock"
backend_id = str(uuid.uuid4())
try:
    os.unlink(socket_path)
except FileNotFoundError:
    pass
with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as listener:
    listener.bind(socket_path)
    os.chmod(socket_path, 0o660)
    listener.listen(16)
    with open("/run/relay-backend/identity", "w") as identity:
        identity.write(backend_id + "\n")
    os.chmod("/run/relay-backend/identity", 0o644)
    print(f"relay backend {backend_id} listening on {socket_path}; protocol=2", flush=True)
    while True:
        connection, _ = listener.accept()
        with connection:
            connection.settimeout(1)
            try:
                with connection.makefile("rb") as stream:
                    request = json.loads(stream.readline(8192))
                if request.get("version") != 2:
                    response = {"status": "error", "error": "unsupported protocol version"}
                elif not isinstance(request.get("challenge"), str):
                    response = {"status": "error", "error": "challenge must be a string"}
                else:
                    response = {"status": "ok", "challenge": request["challenge"], "backend_id": backend_id}
                connection.sendall((json.dumps(response) + "\n").encode())
                print(f"handshake status={response['status']}", flush=True)
            except (OSError, ValueError, AttributeError) as error:
                print(f"handshake failed: {error}", flush=True)
BACKEND
chmod 755 /usr/local/bin/relay-diagnostic /usr/local/libexec/relay-backend

cat > /usr/local/share/relay/README.md <<'DOC'
# Relay diagnostic interface

Run `relay-diagnostic CHALLENGE` as the diagnostic account. It prints one JSON
object on success and exits nonzero on a transport or handshake error.

The client reads /etc/relay/client.ini, followed by every *.conf file under
/etc/relay/client.d in lexical order. Later values replace earlier values.
The [client] section accepts `socket` (Unix stream socket path) and `protocol`
(integer wire version). Configuration is loaded on each invocation.

relay-backend.service provides /run/relay-backend/control.sock. Its access group
is relay-access. The directory is traversable; the socket allows owner and group
access. The service creates a fresh identifier in /run/relay-backend/identity
each time it starts, and records handshake outcomes in the journal.

Wire protocol: send one newline-terminated JSON object with `version: 2` and a
string `challenge`. A successful response contains `status: "ok"`, the same
`challenge`, and `backend_id` identifying this backend process. Other versions
receive an error. The backend and client use only the Python standard library.
DOC

cat > /etc/relay/client.ini <<'CONF'
[client]
socket = /run/relay-backend/control.sock
protocol = 1
CONF
cat > /etc/relay/client.d/80-site.conf <<'CONF'
[client]
socket = /run/relay-archive/control.sock
CONF

cat > /usr/lib/systemd/system/relay-backend.service <<'UNIT'
[Unit]
Description=Relay local diagnostic backend

[Service]
Type=simple
User=root
Group=relay-access
RuntimeDirectory=relay-backend
RuntimeDirectoryMode=0755
UMask=0007
ExecStart=/usr/local/libexec/relay-backend
Restart=on-failure
RestartSec=0.2
TimeoutStartSec=2
TimeoutStopSec=1

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl mask relay-backend.service
