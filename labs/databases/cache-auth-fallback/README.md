# cache-auth-fallback: slow metrics from a healthy API

**Level:** Medium · **Time:** 30m · **Tags:** databases, languages, linux-bash, python, redis, systemd

The metrics API at `http://127.0.0.1:8369/metrics` stays available, but
requests repeatedly take the slow computation path. It should reuse its local
cache between requests.

**Task:** restore caching. After restarting `redis-server.service` and
`metrics-api.service`, twelve successive requests must report `"cache": "hit"`
and each finish within 750 ms (one initial request may populate the cache).
Keep Redis authentication enabled and leave the application source in
`/opt/metrics-api/` unchanged.

Check: `make lab-check NAME=cache-auth-fallback` (from the repo root, on your host).
