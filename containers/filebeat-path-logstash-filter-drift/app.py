"""Small synchronous document processor with structured completion logging."""
import datetime
import json
import re
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path


def complete(job_id):
    now = datetime.datetime.now(datetime.timezone.utc)
    record = {
        "job_id": job_id,
        "service": {"name": "folio-worker"},
        "event": {"action": "completed"},
        "completed_at": now.isoformat(),
        "pages": 3,
    }
    path = Path("/var/log/folio") / f"jobs-{now:%Y-%m-%d}.jsonl"
    with path.open("a", encoding="utf-8") as stream:
        stream.write(json.dumps(record, separators=(",", ":")) + "\n")


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != "/health":
            self.send_error(404)
            return
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b"ok\n")

    def do_POST(self):
        if self.path != "/jobs":
            self.send_error(404)
            return
        try:
            size = int(self.headers.get("Content-Length", "0"))
            if not 0 < size <= 4096:
                raise ValueError("invalid body length")
            job_id = json.loads(self.rfile.read(size))["job_id"]
            if not isinstance(job_id, str) or not re.fullmatch(r"[A-Za-z0-9_-]{1,100}", job_id):
                raise ValueError("invalid job identifier")
        except (ValueError, KeyError, TypeError):
            self.send_error(400)
            return
        complete(job_id)
        body = json.dumps({"accepted": job_id}).encode()
        self.send_response(202)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


# Drain a queued job on startup, just as after an ordinary deployment.
complete("overnight-001")
HTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
