#!/usr/bin/env bash
# SPOILER: align collection and filtering with the application's current records.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"

sed -i 's@/var/log/folio/run-\*.ndjson@/var/log/folio/jobs-*.jsonl@' filebeat.yml
sed -i 's/"folio-agent"/"folio-worker"/' pipeline.conf
podman restart -t 0 "${LAB_PROJECT}_filebeat_1" >/dev/null

# The JVMs can still be booting when the runner immediately invokes this fix.
# Wait for real delivery before the short end-result check.
podman exec -i "${LAB_PROJECT}_app_1" /usr/bin/python3 - <<'PY'
import json
import time
import urllib.error
import urllib.request
import uuid

probe = "warmup-" + uuid.uuid4().hex
submitted = False
deadline = time.monotonic() + 180
while time.monotonic() < deadline:
    try:
        if not submitted:
            request = urllib.request.Request(
                "http://127.0.0.1:8080/jobs",
                data=json.dumps({"job_id": probe}).encode(),
                headers={"Content-Type": "application/json"}
            )
            with urllib.request.urlopen(request, timeout=1) as response:
                submitted = response.status == 202
        with urllib.request.urlopen(
            "http://elasticsearch:9200/folio-completions/_search?q=job_id:" + probe,
            timeout=1
        ) as response:
            hits = json.load(response)["hits"]["hits"]
        if any(hit.get("_source", {}).get("job_id") == probe for hit in hits):
            raise SystemExit(0)
    except (OSError, ValueError, KeyError):
        pass
    time.sleep(1)
print("Elasticsearch or the completion pipeline did not become ready")
raise SystemExit(1)
PY
