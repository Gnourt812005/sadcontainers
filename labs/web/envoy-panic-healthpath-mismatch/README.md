# envoy-panic-healthpath-mismatch: gateway sends traffic to unavailable services

**Level:** Medium · **Time:** 25m · **Tags:** applications, envoy, web-servers

The local gateway on port 8643 sends requests to backends even when they are not ready. When a backend becomes ready, traffic should resume only to ready backends.

**Task:** restore that behavior while keeping the backend programs and their readiness configuration unchanged. The gateway must continue to work after a restart.

Check: `make lab-check NAME=envoy-panic-healthpath-mismatch` (from the repo root, on your host).
