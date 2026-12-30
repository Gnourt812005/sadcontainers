import json
import os
import socket
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import parse_qs, urlsplit


class Report(BaseHTTPRequestHandler):
    def do_GET(self):
        body = json.dumps({
            "report": "ready",
            "probe": parse_qs(urlsplit(self.path).query).get("probe", [""])[0],
            "pid": os.getpid(),
            "port": self.server.socket.getsockname()[1],
        }).encode() + b"\n"
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


fds = []
if int(os.environ.get("LISTEN_PID", "0")) == os.getpid():
    fds = list(range(3, 3 + int(os.environ.get("LISTEN_FDS", "0"))))
names = os.environ.get("LISTEN_FDNAMES", "").split(":")
selected = None
if os.environ.get("REPORT_MODE", "auto") != "standalone":
    selected = next((fd for fd, name in zip(fds, names) if name == "report-http"), None)
for fd in fds:
    if fd != selected:
        os.close(fd)

if selected is None:
    server = HTTPServer(("127.0.0.1", 8892), Report)
else:
    server = HTTPServer(("127.0.0.1", 0), Report, bind_and_activate=False)
    server.socket.close()
    server.socket = socket.socket(fileno=selected)
    server.server_address = server.socket.getsockname()
print("listening on %s:%s" % server.socket.getsockname(), flush=True)
server.serve_forever()
