# debug-tunnel-unusable: a silent metrics connection

**Level:** Medium · **Time:** 30m · **Tags:** ssh, linux-bash, systemd

`metrics-tunnel.service` is active and keeps its session to the `relay` account
open, but requests to `http://127.0.0.1:8826/metrics` are dropped immediately.

**Task:** restore that URL so it returns the current random value from
`metrics-endpoint.service` at `http://127.0.0.1:9317/metrics`. Keep the endpoint
on loopback only, with its existing port and behavior. The port 8826 listener
must belong to SSH running as `learner`, using the key-only `relay` account.
That account must be allowed to forward to exactly one destination: the local
metrics endpoint, with no remote forwarding. Keep `ssh.service`,
`metrics-endpoint.service`, and `metrics-tunnel.service` running. The result
must survive restarting all three services; the check performs those restarts.

Check: `make lab-check NAME=debug-tunnel-unusable` (from the repo root, on your host).
