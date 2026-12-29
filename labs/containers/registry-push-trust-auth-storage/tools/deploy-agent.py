#!/usr/bin/env python3
"""Tiny deploy agent: keeps pulling the release image from the registry and
serves the response file shipped inside it on :9183.
Registry trust and credentials come from the environment (SSL_CERT_FILE,
REGISTRY_AUTH_FILE), exactly like any other containers/image client."""
import json, os, subprocess, tarfile, threading, time, shutil
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer

REF = os.environ.get("RELEASE_REF", "registry.lab.test:9549/dispatch-api:release")
PULL = "/var/lib/pulled"
WWW = "/var/www"
os.makedirs(WWW, exist_ok=True)

def sh(*a):
    return subprocess.run(a, capture_output=True, text=True, timeout=60)

def log(msg):
    print(time.strftime("%H:%M:%S"), msg, flush=True)

def sync_once(current):
    r = sh("skopeo", "inspect", "--format", "{{.Digest}}", "docker://" + REF)
    if r.returncode != 0:
        log("inspect failed: " + r.stderr.strip().splitlines()[-1][:300])
        return current
    digest = r.stdout.strip()
    if digest == current:
        return current
    shutil.rmtree(PULL, ignore_errors=True)
    r = sh("skopeo", "copy", "docker://%s@%s" % (REF.rsplit(":", 1)[0], digest), "dir:" + PULL)
    if r.returncode != 0:
        log("pull failed: " + r.stderr.strip().splitlines()[-1][:300])
        return current
    with open(PULL + "/manifest.json") as f:
        layers = [l["digest"].split(":")[1] for l in json.load(f)["layers"]]
    for name in ("dispatch.json", "build-id"):
        for blob in layers:
            with tarfile.open("%s/%s" % (PULL, blob), "r:*") as t:
                try:
                    data = t.extractfile("srv/" + name).read()
                except (KeyError, AttributeError):
                    continue
            with open("%s/%s.tmp" % (WWW, name), "wb") as o:
                o.write(data)
            os.replace("%s/%s.tmp" % (WWW, name), "%s/%s" % (WWW, name))
    with open(WWW + "/digest.tmp", "w") as o:
        o.write(digest + "\n")
    os.replace(WWW + "/digest.tmp", WWW + "/digest")
    log("serving " + digest)
    return digest

def loop():
    cur = None
    while True:
        try:
            cur = sync_once(cur)
        except Exception as e:  # keep the agent alive
            log("error: %r" % e)
        time.sleep(2)

class H(SimpleHTTPRequestHandler):
    def __init__(self, *a, **k):
        super().__init__(*a, directory=WWW, **k)
    def do_GET(self):
        if self.path == "/":
            self.path = "/dispatch.json"
        super().do_GET()

threading.Thread(target=loop, daemon=True).start()
ThreadingHTTPServer(("0.0.0.0", 9183), H).serve_forever()
