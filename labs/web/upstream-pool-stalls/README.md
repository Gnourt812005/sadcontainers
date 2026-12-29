# upstream-pool-stalls: reports time out under load

**Level:** Medium · **Time:** 25m · **Tags:** web-servers, gunicorn, nginx, python

The local reporting service usually answers a single request, but a burst of requests through port 8187 produces gateway timeouts.

**Task:** restore reliable report responses for 24 concurrent requests, each within four seconds, including after the services restart. Keep the application code and proxy deadlines unchanged. The report endpoint is `http://127.0.0.1:8187/report`.

Check: `make lab-check NAME=upstream-pool-stalls` (from the repo root, on your host).
