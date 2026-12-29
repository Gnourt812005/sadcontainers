import http.server
import urllib.error
import urllib.request


upstream = urllib.request.build_opener(urllib.request.ProxyHandler({}))


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if not self.path.startswith("/") or self.path.startswith("//"):
            self.send_error(400)
            return
        try:
            with upstream.open("http://worker:8080" + self.path, timeout=1) as response:
                body = response.read()
                status = response.status
        except urllib.error.HTTPError as error:
            body = error.read()
            status = error.code
        except (urllib.error.URLError, TimeoutError, OSError):
            self.send_error(503, "Conversion upstream unavailable")
            return
        self.send_response(status)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


http.server.ThreadingHTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
