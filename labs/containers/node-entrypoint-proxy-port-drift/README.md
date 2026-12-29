# node-entrypoint-proxy-port-drift: gateway errors after a release

**Level:** Medium · **Time:** 25m · **Tags:** docker, podman, nginx

The Atlas service is unavailable through its gateway at `http://127.0.0.1:8731/`. The backend repeatedly exits after a release.

**Task:** restore the service through the gateway. The response must match the release manifest packaged with the application, and the application source must remain unchanged. Both services must keep running after the stack is recreated.

Check: `make lab-check NAME=node-entrypoint-proxy-port-drift` (from the repo root, on your host).
