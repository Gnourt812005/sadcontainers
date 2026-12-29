"""Tiny Ollama-compatible stand-in: deterministic, no model, no downloads."""
import json
import re
import socket
import sys
from collections import Counter
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

MODELS = ["triage-mini:q4"]
SUMMARIES = {
    "E_DISK": "disk pressure on a data volume",
    "E_TLS": "certificate or handshake failure",
    "E_QUEUE": "work queue backlog",
    "E_AUTH": "repeated authentication failures",
    "E_DNS": "name resolution failures",
}
HOST = socket.gethostname()


def analyse(prompt):
    counts = Counter(re.findall(r"level=ERROR code=(\w+)", prompt))
    findings = [{"code": c, "count": n, "summary": SUMMARIES.get(c, "unclassified")}
                for c, n in sorted(counts.items())]
    return json.dumps({"findings": findings})


class Handler(BaseHTTPRequestHandler):
    def send_json(self, status, obj):
        body = json.dumps(obj).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path == "/api/tags":
            self.send_json(200, {"models": [{"name": m} for m in MODELS]})
        elif self.path == "/api/version":
            self.send_json(200, {"version": "0.0-fixture"})
        else:
            self.send_json(404, {"error": "not found"})

    def do_POST(self):
        if self.path != "/api/generate":
            return self.send_json(404, {"error": "not found"})
        req = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))) or b"{}")
        model = req.get("model", "")
        stream = req.get("stream", True)  # like Ollama, streaming is the default
        line = f"generate model={model} stream={stream} prompt={req.get('prompt', '')[:60]!r}"
        print(line, flush=True)
        with open("/tmp/requests.log", "a") as f:  # also kept for log drivers that drop stdout
            f.write(line + "\n")
        if model not in MODELS:
            return self.send_json(404, {"error": f"model '{model}' not found"})
        text = analyse(req.get("prompt", ""))
        base = {"model": model, "served_by": HOST}
        if not stream:
            return self.send_json(200, {**base, "response": text, "done": True})
        self.send_response(200)
        self.send_header("Content-Type", "application/x-ndjson")
        self.end_headers()
        for i in range(0, len(text), 16):
            self.wfile.write(json.dumps({**base, "response": text[i:i + 16], "done": False}).encode() + b"\n")
        self.wfile.write(json.dumps({**base, "response": "", "done": True}).encode() + b"\n")

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    print("fixture listening on :11434", file=sys.stderr, flush=True)
    ThreadingHTTPServer(("0.0.0.0", 11434), Handler).serve_forever()
