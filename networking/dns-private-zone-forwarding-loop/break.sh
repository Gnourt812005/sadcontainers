#!/usr/bin/env bash
# SPOILER: a self-forwarding cache hides a retired zone and stale maintained address.
set -euo pipefail

# Dedicated units isolate this fixture from the packages' default port-53 services.
systemctl disable --now named.service unbound.service >/dev/null 2>&1 || true
install -d -m 755 /etc/cedar/zones /etc/cedar/archive /srv/cedar /usr/local/libexec

cat > /srv/cedar/contract.env <<'EOF'
SERVICE_NAME=gateway.cedar.test
CANONICAL_NAME=worker-7.cedar.test
SERVICE_ADDRESS=127.0.0.42
SERVICE_PORT=18081
SERVICE_PATH=/ready
EXPECTED_BODY=cedar-discovery-ready
RESOLVER_ADDRESS=127.0.0.1
RESOLVER_PORT=11553
EOF

cat > /etc/cedar/cache.conf <<'EOF'
server:
    interface: 127.0.0.1
    port: 11553
    do-ip6: no
    do-not-query-localhost: no
    access-control: 127.0.0.0/8 allow
    username: ""
    chroot: ""
    directory: "/etc/cedar"
    pidfile: "/run/cedar-cache/unbound.pid"
    use-syslog: no
    logfile: ""
    verbosity: 1
    module-config: "iterator"
    local-zone: "test." nodefault
forward-zone:
    name: "cedar.test."
    forward-addr: 127.0.0.1@11553
    forward-first: no
EOF

cat > /etc/cedar/authority.conf <<'EOF'
options {
    directory "/var/cache/bind";
    listen-on port 11653 { 127.0.0.1; };
    listen-on-v6 { none; };
    recursion no;
    allow-query { 127.0.0.0/8; };
    dnssec-validation no;
    pid-file "/run/cedar-authority/named.pid";
    session-keyfile "/run/cedar-authority/session.key";
    notify no;
};
controls {};
zone "cedar.test" {
    type primary;
    file "/etc/cedar/archive/cedar.test.zone";
};
EOF

cat > /etc/cedar/archive/cedar.test.zone <<'EOF'
$ORIGIN cedar.test.
$TTL 30
@ IN SOA ns.cedar.test. hostmaster.cedar.test. ( 2026120101 60 30 3600 30 )
  IN NS ns.cedar.test.
ns IN A 127.0.0.1
gateway IN CNAME worker-2.cedar.test.
worker-2 IN A 127.0.0.44
EOF

cat > /etc/cedar/zones/cedar.test.zone <<'EOF'
$ORIGIN cedar.test.
$TTL 30
@ IN SOA ns.cedar.test. hostmaster.cedar.test. ( 2026122201 60 30 3600 30 )
  IN NS ns.cedar.test.
ns IN A 127.0.0.1
gateway IN CNAME worker-7.cedar.test.
worker-7 IN A 127.0.0.43
EOF

cat > /usr/local/libexec/cedar-http <<'EOF'
#!/usr/bin/env python3
from http.server import BaseHTTPRequestHandler, HTTPServer


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != "/ready":
            self.send_error(404)
            return
        body = b"cedar-discovery-ready\n"
        self.send_response(200)
        self.send_header("Content-Type", "text/plain")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


HTTPServer(("127.0.0.42", 18081), Handler).serve_forever()
EOF

cat > /usr/local/bin/cedar-probe <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
source /srv/cedar/contract.env
answer=$(dig @"$RESOLVER_ADDRESS" -p "$RESOLVER_PORT" "$SERVICE_NAME" A \
    +time=1 +tries=1 +noall +answer)
address=$(awk '$4 == "A" {print $5; exit}' <<< "$answer")
[[ -n $address ]] || { echo "endpoint discovery returned no address" >&2; exit 1; }
exec curl --noproxy '*' --fail --silent --show-error --max-time 2 \
    --resolve "$SERVICE_NAME:$SERVICE_PORT:$address" \
    "http://$SERVICE_NAME:$SERVICE_PORT$SERVICE_PATH"
EOF
chmod 755 /usr/local/bin/cedar-probe /usr/local/libexec/cedar-http

cat > /etc/systemd/system/cedar-cache.service <<'EOF'
[Unit]
Description=Cedar caching DNS service
After=network.target

[Service]
RuntimeDirectory=cedar-cache
ExecStart=/usr/sbin/unbound -d -c /etc/cedar/cache.conf
Restart=on-failure
TimeoutStopSec=1

[Install]
WantedBy=multi-user.target
EOF

cat > /etc/systemd/system/cedar-authority.service <<'EOF'
[Unit]
Description=Cedar authoritative DNS service
After=network.target

[Service]
User=bind
Group=bind
RuntimeDirectory=cedar-authority
ExecStart=/usr/sbin/named -g -n 1 -c /etc/cedar/authority.conf
Restart=on-failure
TimeoutStopSec=1

[Install]
WantedBy=multi-user.target
EOF

cat > /etc/systemd/system/cedar-http.service <<'EOF'
[Unit]
Description=Cedar discovery HTTP endpoint
After=network.target

[Service]
User=www-data
ExecStart=/usr/bin/python3 /usr/local/libexec/cedar-http
Restart=on-failure
TimeoutStopSec=1

[Install]
WantedBy=multi-user.target
EOF

# The validator checks the PID directory before systemd's RuntimeDirectory runs.
install -d -m 755 /run/cedar-cache
unbound-checkconf /etc/cedar/cache.conf
named-checkconf -z /etc/cedar/authority.conf
systemctl daemon-reload
systemctl enable --now cedar-authority.service cedar-cache.service cedar-http.service >/dev/null
# Poll only healthy fixture components; do not wait for the deliberate DNS loop.
for attempt in {1..6}; do
    if systemctl is-active --quiet cedar-cache.service \
        && ss -H -lun 'sport = :11553' | grep -q '127.0.0.1:11553' \
        && dig @127.0.0.1 -p 11653 cedar.test SOA +time=1 +tries=1 +short | grep -q 'ns.cedar.test.' \
        && curl --noproxy '*' -fsS --max-time 1 http://127.0.0.42:18081/ready >/dev/null 2>&1; then
        exit 0
    fi
    sleep 0.1
done
echo 'fixture services did not become ready' >&2
exit 1
