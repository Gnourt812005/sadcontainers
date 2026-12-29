"""Log analyst: watches /in/batch.log, asks the inference API for findings,
publishes /out/incident-digest.json."""
import json
import os
import re
import time
import urllib.request

URL = os.environ["OLLAMA_URL"].rstrip("/")
MODEL = os.environ["OLLAMA_MODEL"]
STREAM = os.environ.get("OLLAMA_STREAM", "false").lower() == "true"
BATCH = "/in/batch.log"
DIGEST = "/out/incident-digest.json"


def log(msg):
    print(time.strftime("%H:%M:%S"), msg, flush=True)


def infer(text):
    payload = json.dumps({"model": MODEL, "prompt": "Summarise incidents:\n" + text,
                          "stream": STREAM}).encode()
    req = urllib.request.Request(URL + "/api/generate", payload,
                                 {"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=5) as resp:
        reply = json.loads(resp.read())
    return reply["served_by"], reply["model"], json.loads(reply["response"])["findings"]


def publish(doc):
    tmp = DIGEST + ".tmp"
    with open(tmp, "w") as f:
        json.dump(doc, f, indent=2)
    os.replace(tmp, DIGEST)


def main():
    log(f"analyst up, inference at {URL}, model {MODEL}")
    done = None
    while True:
        try:
            text = open(BATCH).read()
        except FileNotFoundError:
            time.sleep(0.5)
            continue
        m = re.match(r"# batch=(\S+)", text)
        batch_id = m.group(1) if m else None
        if batch_id is None or batch_id == done:
            time.sleep(0.5)
            continue
        try:
            served_by, model, findings = infer(text)
            publish({"batch_id": batch_id, "model": model, "served_by": served_by,
                     "findings": findings})
        except Exception as exc:
            log(f"batch {batch_id}: failed ({type(exc).__name__}: {exc}); retrying")
            time.sleep(1)
            continue
        done = batch_id
        log(f"batch {batch_id}: published {len(findings)} findings")


main()
