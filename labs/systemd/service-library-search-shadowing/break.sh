#!/usr/bin/env bash
# SPOILER: install two library builds and configure both services to select the retired build.
set -euo pipefail

mkdir -p /opt/badge/{approved,retired} /etc/badge /usr/local/libexec /etc/systemd/system/badge-front.service.d /etc/systemd/system/badge-worker.service.d
# Both builds export the same interface, but report their own release value.
cat > /tmp/badge.c <<'C'
#ifndef BADGE_VALUE
#define BADGE_VALUE 42
#endif
int badge_value(void) { return BADGE_VALUE; }
C
gcc -shared -fPIC -Wl,-soname,libbadge.so -o /opt/badge/approved/libbadge.so /tmp/badge.c
gcc -shared -fPIC -Wl,-soname,libbadge.so -DBADGE_VALUE=17 -o /opt/badge/retired/libbadge.so /tmp/badge.c
rm /tmp/badge.c

cat > /usr/local/libexec/badge-server <<'PY'
#!/usr/bin/python3
import ctypes
import http.server
import sys

port = int(sys.argv[1])
with open(sys.argv[2], encoding="utf-8") as config:
    library = config.read().strip()
badge = ctypes.CDLL(library)
badge.badge_value.restype = ctypes.c_int

class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != "/badge":
            self.send_error(404)
            return
        body = f"badge={badge.badge_value()}\n".encode()
        self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

http.server.HTTPServer(("127.0.0.1", port), Handler).serve_forever()
PY
chmod 755 /usr/local/libexec/badge-server
printf '%s\n' 'libbadge.so' > /etc/badge/front.conf
printf '%s\n' '/opt/badge/retired/libbadge.so' > /etc/badge/worker.conf
for app in front worker; do
  if [[ $app == front ]]; then port=8671; else port=8672; fi
  cat > "/etc/systemd/system/badge-$app.service" <<UNIT
[Unit]
Description=Badge $app application

[Service]
ExecStart=/usr/local/libexec/badge-server $port /etc/badge/$app.conf
Restart=always

[Install]
WantedBy=multi-user.target
UNIT
  cat > "/etc/systemd/system/badge-$app.service.d/library.conf" <<'UNIT'
[Service]
Environment="LD_LIBRARY_PATH=/opt/badge/retired:/opt/badge/approved"
UNIT
done
systemctl daemon-reload
systemctl enable --now badge-front.service badge-worker.service >/dev/null
