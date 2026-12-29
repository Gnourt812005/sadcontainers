# etcd-client-trust-mismatch: configuration reader unavailable

**Level:** Medium · **Time:** 25m · **Tags:** databases, etcd, linux-bash, ssl, systemd

The local configuration reader cannot retrieve its banner from the running etcd service. The reader is managed by `config-reader.service` and its output belongs in `/run/config-reader/banner`.

**Task:** restore the reader so it retrieves the seeded banner from etcd on port 12479. The service must continue to require client certificates, and the fix must survive restarting both services.

Check: `make lab-check NAME=etcd-client-trust-mismatch` (from the repo root, on your host).
