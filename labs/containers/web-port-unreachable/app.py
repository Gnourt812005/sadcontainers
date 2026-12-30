import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlsplit


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        request = urlsplit(self.path)
        if request.path == "/health":
            body = "healthy\n"
        elif request.path == "/track":
            parcel = parse_qs(request.query).get("id", [""])[0]
            if not parcel or len(parcel) > 128 or not all(c.isascii() and (c.isalnum() or c == "-") for c in parcel):
                self.send_error(400)
                return
            body = f"Parcel {parcel}: in transit\n"
        else:
            self.send_error(404)
            return
        data = body.encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/plain")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


ThreadingHTTPServer((os.environ["WEB_BIND"], int(os.environ["WEB_PORT"])), Handler).serve_forever()
