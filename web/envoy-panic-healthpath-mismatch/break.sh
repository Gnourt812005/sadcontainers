#!/usr/bin/env bash
# SPOILER: install two readiness-controlled backends and a misconfigured Envoy cluster.
set -euo pipefail
mkdir -p /etc/harbor /var/lib/harbor /usr/local/libexec /etc/envoy
cat > /etc/harbor/backend.conf <<'S'
READINESS_PATH=/ready
S
cat > /usr/local/libexec/harbor-backend <<'S'
#!/usr/bin/python3
import http.server
import os
import sys

name, port = sys.argv[1], int(sys.argv[2])
settings = dict(line.strip().split('=', 1) for line in open('/etc/harbor/backend.conf') if '=' in line)
state = '/var/lib/harbor/' + name + '.ready'
counter = '/var/lib/harbor/' + name + '.requests'

class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == settings['READINESS_PATH']:
            self.send_response(200 if open(state).read().strip() == 'ready' else 503)
            self.end_headers()
        elif self.path == '/':
            with open(counter, 'r+') as f:
                count = int(f.read()) + 1
                f.seek(0)
                f.write(str(count) + '\n')
                f.truncate()
            self.send_response(200)
            self.end_headers()
            self.wfile.write((name + '\n').encode())
        else:
            self.send_response(404)
            self.end_headers()
    def log_message(self, fmt, *args):
        pass

http.server.HTTPServer(('127.0.0.1', port), Handler).serve_forever()
S
chmod 755 /usr/local/libexec/harbor-backend
for name in amber blue; do
  echo down > "/var/lib/harbor/$name.ready"
  echo 0 > "/var/lib/harbor/$name.requests"
done
cat > /etc/systemd/system/harbor-backend@.service <<'S'
[Unit]
Description=Harbor backend %i
[Service]
EnvironmentFile=/etc/harbor/%i.env
ExecStart=/usr/local/libexec/harbor-backend %i ${PORT}
Restart=always
[Install]
WantedBy=multi-user.target
S
printf 'PORT=19081\n' > /etc/harbor/amber.env
printf 'PORT=19082\n' > /etc/harbor/blue.env
cat > /etc/envoy/harbor.yaml <<'S'
admin:
  address:
    socket_address: { address: 127.0.0.1, port_value: 19901 }
static_resources:
  listeners:
  - name: gateway
    address:
      socket_address: { address: 127.0.0.1, port_value: 8643 }
    filter_chains:
    - filters:
      - name: envoy.filters.network.http_connection_manager
        typed_config:
          "@type": type.googleapis.com/envoy.extensions.filters.network.http_connection_manager.v3.HttpConnectionManager
          stat_prefix: gateway
          route_config:
            name: local_routes
            virtual_hosts:
            - name: harbor
              domains: ["*"]
              routes:
              - match: { prefix: "/" }
                route: { cluster: harbor }
          http_filters:
          - name: envoy.filters.http.router
            typed_config:
              "@type": type.googleapis.com/envoy.extensions.filters.http.router.v3.Router
  clusters:
  - name: harbor
    connect_timeout: 0.5s
    type: STATIC
    lb_policy: ROUND_ROBIN
    common_lb_config:
      healthy_panic_threshold: { value: 50 }
    health_checks:
    - timeout: 0.5s
      interval: 1s
      no_traffic_interval: 1s
      no_traffic_healthy_interval: 1s
      unhealthy_threshold: 1
      healthy_threshold: 1
      http_health_check: { path: /healthz }
    load_assignment:
      cluster_name: harbor
      endpoints:
      - lb_endpoints:
        - endpoint:
            address:
              socket_address: { address: 127.0.0.1, port_value: 19081 }
        - endpoint:
            address:
              socket_address: { address: 127.0.0.1, port_value: 19082 }
S
cat > /etc/systemd/system/harbor-gateway.service <<'S'
[Unit]
Description=Harbor gateway
After=network.target harbor-backend@amber.service harbor-backend@blue.service
[Service]
ExecStart=/usr/bin/envoy -c /etc/envoy/harbor.yaml --service-cluster harbor
Restart=always
[Install]
WantedBy=multi-user.target
S
sha256sum /usr/local/libexec/harbor-backend /etc/harbor/backend.conf /etc/harbor/amber.env /etc/harbor/blue.env /etc/systemd/system/harbor-backend@.service > /var/lib/harbor/manifest.sha256
systemctl daemon-reload
systemctl enable --now harbor-backend@amber harbor-backend@blue harbor-gateway
