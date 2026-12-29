# redis-worker-queue-acl-output: document backlog

**Level:** Hard · **Time:** 40m · **Tags:** databases, gunicorn, redis, web-servers, python, systemd

The document API on `127.0.0.1:9371` rejects submissions while local traffic
continues and its backlog grows. The deployment lives under `/opt/docflow`;
`GET /metrics` reports pending work, and `POST /jobs` accepts JSON containing
an `id` and `text`. Results belong in `/var/lib/docflow/results/<id>.json`.

**Task:** restore processing with the existing application and continuous traffic.
Keep pending work below 24 and allow fifteen consecutive submissions to succeed.
Every seeded and newly accepted job must produce its uppercase text and word
count, including after the worker restarts. Preserve queued work, authentication,
application source, and the overload threshold. Run the worker as `docworker`.

Check: `make lab-check NAME=redis-worker-queue-acl-output` (from the repo root, on your host).
