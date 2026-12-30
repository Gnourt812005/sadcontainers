#!/usr/bin/env bash
# SPOILER: a retired server allowance and a LAN destination hide behind a live SSH session.
set -euo pipefail

useradd -m -s /bin/bash relay
install -d -m 700 -o learner -g learner /home/learner/.ssh
install -d -m 700 -o relay -g relay /home/relay/.ssh
ssh-keygen -q -t ed25519 -N '' -f /home/learner/.ssh/metrics_key
cp /home/learner/.ssh/metrics_key.pub /home/relay/.ssh/authorized_keys
chmod 600 /home/relay/.ssh/authorized_keys
chown -R relay:relay /home/relay/.ssh
ssh-keygen -A
install -d /run/sshd /usr/local/libexec
lan=$(ip -4 -o addr show scope global | awk 'NR==1 {split($4,a,"/"); print a[1]}')
[[ -n $lan ]]
printf '%s cedar-node\n' "$lan" >> /etc/hosts
awk '{print "127.0.0.1 " $1 " " $2}' /etc/ssh/ssh_host_ed25519_key.pub > /home/learner/.ssh/known_hosts
cat > /home/learner/.ssh/metrics.conf <<'CONF'
Host metrics-gateway
    HostName 127.0.0.1
    User relay
    IdentityFile /home/learner/.ssh/metrics_key
    IdentitiesOnly yes
    BatchMode yes
    StrictHostKeyChecking yes
    ExitOnForwardFailure yes
    ServerAliveInterval 15
    LocalForward 127.0.0.1:8826 cedar-node:9317
CONF
chown -R learner:learner /home/learner/.ssh
chmod 600 /home/learner/.ssh/metrics.conf
cat > /etc/ssh/sshd_config.d/40-relay.conf <<'CONF'
Match User relay
    AuthenticationMethods publickey
    PasswordAuthentication no
    KbdInteractiveAuthentication no
    AllowTcpForwarding local
    PermitOpen cedar-node:9316
    PermitTTY no
    AllowAgentForwarding no
    X11Forwarding no
Match all
CONF
cat > /usr/local/libexec/cedar-metrics.py <<'PY'
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import secrets

value = f"cedar_samples {secrets.randbelow(10**15)}\n".encode()
Path("/run/cedar-metrics/value").write_bytes(value)

class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != "/metrics":
            self.send_error(404)
            return
        self.send_response(200)
        self.send_header("Content-Type", "text/plain")
        self.send_header("Content-Length", str(len(value)))
        self.end_headers()
        self.wfile.write(value)

ThreadingHTTPServer(("127.0.0.1", 9317), Handler).serve_forever()
PY
cat > /etc/systemd/system/metrics-endpoint.service <<'UNIT'
[Unit]
Description=Cedar metrics endpoint
After=network.target

[Service]
RuntimeDirectory=cedar-metrics
ExecStart=/usr/bin/python3 /usr/local/libexec/cedar-metrics.py
Restart=on-failure

[Install]
WantedBy=multi-user.target
UNIT
cat > /etc/systemd/system/metrics-tunnel.service <<'UNIT'
[Unit]
Description=Cedar metrics connection
After=ssh.service metrics-endpoint.service
Wants=ssh.service metrics-endpoint.service

[Service]
User=learner
ExecStart=/usr/bin/ssh -NT -F /home/learner/.ssh/metrics.conf metrics-gateway
Restart=always
RestartSec=0.25

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now metrics-endpoint.service ssh.service
systemctl restart ssh.service
systemctl enable --now metrics-tunnel.service
for attempt in {1..16}; do
    # Rootless root lacks SYS_PTRACE: only learner can see learner's sockets.
    if runuser -u learner -- ss -H -ltnp 'sport = :8826' | grep '"ssh"' >/dev/null &&
        curl --noproxy '*' -fsS --max-time 0.2 http://127.0.0.1:9317/metrics >/dev/null; then
        exit 0
    fi
    sleep 0.2
done
echo 'Services did not become ready.' >&2
exit 1
