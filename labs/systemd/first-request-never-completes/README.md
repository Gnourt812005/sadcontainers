# first-request-never-completes: the report that never arrives

**Level:** Medium · **Time:** 25m · **Tags:** systemd, linux-bash, web-servers

Meridian's rarely used report endpoint at `http://127.0.0.1:8891/` accepts a
connection, but the first request hangs until the client gives up. The
`meridian-report.service` service then shows active without errors.

**Task:** restore on-demand reports at that exact address. With the service
stopped and `meridian-report.socket` active, a request must return HTTP 200 and
JSON containing `"report": "ready"` in under three seconds, starting the service.
The listener must remain owned by systemd and be used directly by the report
service. The same behavior must work after the service is stopped again;
disabling the socket, running permanently, using another port, or adding a relay
is not a fix.

Keep `/usr/local/libexec/meridian-report.py` unchanged. The checker stops the
service before each of two requests, verifies each response comes from this
app in `meridian-report.service`, and leaves the service running afterward.

Check: `make lab-check NAME=first-request-never-completes` (from the repo root, on your host).
