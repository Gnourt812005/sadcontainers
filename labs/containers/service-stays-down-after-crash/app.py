import os
import uuid
from http.server import BaseHTTPRequestHandler, HTTPServer

START_ID = uuid.uuid4().hex


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != "/":
            self.send_error(404)
            return
        body = f"label-api {START_ID}\n".encode()
        self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_POST(self):
        if self.path != "/simulate-fatal":
            self.send_error(404)
            return
        self.send_response(204)
        self.end_headers()
        self.wfile.flush()
        os._exit(0)


HTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
