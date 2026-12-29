# haproxy-backend-port-health-drift: unavailable web service

**Level:** Medium · **Time:** 25m · **Tags:** web-servers, docker, haproxy, nginx, podman

The published service at `http://127.0.0.1:8586/` returns service-unavailable errors, although both web containers are running.

**Task:** restore service through the proxy so that both web backends handle requests. Keep the backend ports unpublished.

Check: `make lab-check NAME=haproxy-backend-port-health-drift` (from the repo root, on your host).
