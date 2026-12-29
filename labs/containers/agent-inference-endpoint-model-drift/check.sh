#!/usr/bin/env bash
# SPOILER: original sources must be running; a fresh batch must be digested by the
# real backend (checked in its request log); then the stack is recreated from
# scratch (volumes included) and a second batch must be digested too.
set -u
exec python3 -I - <<'PY'
import hashlib, json, os, random, subprocess, sys, time

P = os.environ["LAB_PROJECT"]
AGENT, BACKEND = f"{P}_analyst_1", f"{P}_backend_1"
HASH = {"/opt/analyst/agent.py": "ae8be4320fcf9f15bf521ea1200f220516fb6ac3e228738bf430d09fb0616594",
        "/opt/backend/fixture.py": "47cf2e2bf306318d509ea5b7207ff1b3e9e7e22ea15621e4b090e5b6f31f24e8"}
CODES = ["E_DISK", "E_TLS", "E_QUEUE", "E_AUTH", "E_DNS", "E_ODD"]


def run(*cmd, inp=None, timeout=60):
    r = subprocess.run(cmd, input=inp, capture_output=True, text=True, timeout=timeout)
    return r.returncode, r.stdout


def fail(msg):
    print(msg)
    sys.exit(1)


def sources_ok():
    for ctr, path in ((AGENT, "/opt/analyst/agent.py"), (BACKEND, "/opt/backend/fixture.py")):
        rc, out = run("podman", "exec", ctr, "sha256sum", path)
        if rc or out.split()[0] != HASH[path]:
            return False
        rc, out = run("podman", "exec", ctr, "cat", "/proc/1/cmdline")
        if rc or path not in out:
            return False
    return True


def one_batch():
    bid = "b%08x" % random.getrandbits(32)
    codes = random.sample(CODES, 3)
    want, lines = {}, [f"# batch={bid}"]
    for i in range(random.randint(6, 12)):
        c = random.choice(codes)
        lvl = random.choice(["ERROR", "ERROR", "WARN", "INFO"])
        lines.append(f"2026-12-22T10:00:{i:02d}Z svc{i % 3} level={lvl} code={c} msg=sample")
        if lvl == "ERROR":
            want[c] = want.get(c, 0) + 1
    # clear any old digest, then publish the batch atomically
    run("podman", "exec", AGENT, "rm", "-f", "/out/incident-digest.json")
    rc, _ = run("podman", "exec", "-i", AGENT, "sh", "-c",
                "cat > /in/.new && mv /in/.new /in/batch.log", inp="\n".join(lines) + "\n")
    if rc:
        return "cannot drop a batch into the analyst's inbox"
    deadline = time.time() + 15
    doc = None
    while time.time() < deadline:
        rc, out = run("podman", "exec", AGENT, "cat", "/out/incident-digest.json")
        if rc == 0:
            try:
                doc = json.loads(out)
            except ValueError:
                doc = None
            if doc and doc.get("batch_id") == bid:
                break
        time.sleep(0.5)
    else:
        return "no digest for the fresh batch within 15s"
    got = {f.get("code"): f.get("count") for f in doc.get("findings", [])}
    if got != want:
        return "digest findings do not match the batch"
    rc, host = run("podman", "exec", BACKEND, "hostname")
    if doc.get("served_by") != host.strip():
        return "digest was not produced by the stack's backend"
    rc, logs = run("podman", "exec", BACKEND, "cat", "/tmp/requests.log")
    if bid not in logs:
        return "backend never saw the batch"
    return None


if not sources_ok():
    fail("the original analyst and backend must be running unchanged")
err = one_batch()
if err:
    fail(err)
# Recreate everything, volumes included: the fix must live in the stack definition.
run("podman-compose", "-p", P, "down", "-v", "-t", "0", timeout=120)
rc, _ = run("podman-compose", "-p", P, "up", "-d", timeout=180)
if rc:
    fail("stack failed to come back up")
time.sleep(2)
if not sources_ok():
    fail("the original analyst and backend must be running unchanged")
err = one_batch()
if err:
    fail("after recreation: " + err)
PY
