#!/usr/bin/env bash
# SPOILER: require a fresh, genuine completion through the intact logging stack.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"
fail() { echo "$*"; exit 1; }

for service in app filebeat logstash elasticsearch; do
  [[ $(podman inspect --format '{{.State.Running}}' "${LAB_PROJECT}_${service}_1" 2>/dev/null) == true ]] ||
    fail "the $service container is not running"
done
[[ -s .app-image-id ]] || fail 'the application image baseline is missing'
[[ $(podman inspect --format '{{.Image}}' "${LAB_PROJECT}_app_1") == "$(cat .app-image-id)" ]] ||
  fail 'the application image has changed'

# Use Python already installed in the app image; no host jq/Python dependency.
podman exec -i "${LAB_PROJECT}_app_1" /usr/bin/python3 - <<'PY'
import hashlib
import json
from pathlib import Path
import time
import urllib.error
import urllib.request
import uuid


def fail(reason):
    print(reason)
    raise SystemExit(1)


def contains_record(source, record):
    # Beats/Logstash enrich nested ECS objects, including event.original.
    # Preserve every application field without rejecting added metadata.
    if isinstance(record, dict):
        return isinstance(source, dict) and all(
            key in source and contains_record(source[key], value)
            for key, value in record.items()
        )
    return source == record


expected = "b3ef3301ac94259241dffded809e9434d80beffbdb13797e3ba623d1ddc58a43"
if hashlib.sha256(Path("/opt/folio/app.py").read_bytes()).hexdigest() != expected:
    fail("the application's code or logging format has changed")
if Path("/proc/1/cmdline").read_bytes().split(b"\0")[:3] != [
    b"/usr/bin/python3", b"-u", b"/opt/folio/app.py"
]:
    fail("the original application must remain the running entrypoint")

job_id = "verify-" + uuid.uuid4().hex
payload = json.dumps({"job_id": job_id}).encode()
request = urllib.request.Request(
    "http://127.0.0.1:8080/jobs", data=payload,
    headers={"Content-Type": "application/json"}, method="POST"
)
try:
    with urllib.request.urlopen(request, timeout=0.8) as response:
        if response.status != 202 or json.load(response).get("accepted") != job_id:
            fail("the application did not accept the fresh job")
except (OSError, ValueError):
    fail("the application did not accept the fresh job")

# Compare indexed fields to the application's own newly written JSON record.
record = None
for path in Path("/var/log/folio").glob("jobs-*.jsonl"):
    for line in path.read_text().splitlines():
        try:
            candidate = json.loads(line)
        except ValueError:
            continue
        if candidate.get("job_id") == job_id:
            record = candidate
if not record or record.get("service") != {"name": "folio-worker"} or \
        record.get("event") != {"action": "completed"} or record.get("pages") != 3:
    fail("the application did not write its normal completion record")

query = json.dumps({"query": {"match_phrase": {"job_id": job_id}}, "size": 10}).encode()
request = urllib.request.Request(
    "http://elasticsearch:9200/folio-completions/_search", data=query,
    headers={"Content-Type": "application/json"}, method="POST"
)
deadline = time.monotonic() + 7
last_problem = "no matching completion document was returned"
while time.monotonic() < deadline:
    try:
        with urllib.request.urlopen(request, timeout=0.5) as response:
            hits = json.load(response)["hits"]["hits"]
        for hit in hits:
            source = hit.get("_source", {})
            if hit.get("_index") != "folio-completions":
                continue
            if not contains_record(source, record):
                last_problem = "the indexed document does not preserve the application's completion fields"
                continue
            if source.get("agent", {}).get("type") != "filebeat":
                last_problem = "the indexed completion lacks Filebeat collector metadata"
                continue
            if source.get("input", {}).get("type") != "filestream":
                last_problem = "the indexed completion lacks filestream input metadata"
                continue
            if source.get("labels", {}).get("pipeline") != "folio-ingest":
                last_problem = "the indexed completion lacks the Logstash pipeline marker"
                continue
            if not source.get("log", {}).get("file", {}).get("path", "").startswith("/var/log/folio/jobs-"):
                last_problem = "the indexed completion lacks the application's log-file path"
                continue
            print("fresh completion is searchable with its collector and pipeline metadata")
            raise SystemExit(0)
    except (OSError, ValueError, KeyError):
        pass
    time.sleep(0.25)
fail("fresh completion check failed: " + last_problem)
PY
