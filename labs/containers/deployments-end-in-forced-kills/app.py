import re
import signal
import threading
import time
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlsplit

DATA = Path('/data')
stopping = threading.Event()
worker = None


def render(token):
    time.sleep(4)
    (DATA / (token + '.invoice')).write_text('invoice ' + token + ' complete\n')


class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        global worker
        token = parse_qs(urlsplit(self.path).query).get('id', [''])[0]
        if not re.fullmatch(r'[a-zA-Z0-9-]{1,100}', token) or (worker is not None and worker.is_alive()):
            self.send_error(400)
            return
        worker = threading.Thread(target=render, args=(token,))
        worker.start()
        self.send_response(202)
        self.end_headers()

    def do_GET(self):
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b'ready\n')


signal.signal(signal.SIGTERM, lambda *_: stopping.set())
server = HTTPServer(('0.0.0.0', 8080), Handler)
server.timeout = 0.1
while not stopping.is_set():
    server.handle_request()
server.server_close()
if worker is not None:
    worker.join()
(DATA / 'drained.log').write_text('drained\n')
