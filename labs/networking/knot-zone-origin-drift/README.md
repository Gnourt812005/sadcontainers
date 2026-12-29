# knot-zone-origin-drift: local sites cannot be resolved

**Level:** Medium · **Time:** 25m · **Tags:** dns, linux-bash

Two local sites respond when their addresses are supplied explicitly, but ordinary name resolution does not get clients to both sites reliably.

**Task:** restore access to `manual.lab.test` and `events.lab.test` on port 8753 over both IPv4 and IPv6. Keep the web-server configuration unchanged and do not add hosts-file overrides. The sites must still work after the DNS service restarts.

Check: `make lab-check NAME=knot-zone-origin-drift` (from the repo root, on your host).
