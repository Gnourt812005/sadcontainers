# shipper-exits-before-ready: the silent departure

**Level:** Medium · **Time:** 25m · **Tags:** linux-bash, systemd, strace

The Harbor log shipper used to handle a small spool. With today's backlog,
`harbor-shipper.service` exits immediately and reports only
`startup failed (code 7)`. The vendor provides no debug mode.

**Task:** restore the service under systemd, running as a non-root user. It must
stay active, hold all 90 files in `/var/spool/harbor-shipper/` open, and deliver
new lines from several randomly selected spool files to
`/var/log/harbor-shipper/received.log` within a few seconds, including after a
service restart. Preserve every spool file at its current location and retain
its existing contents. Do not modify `/usr/local/libexec/harbor-shipper`.
The check appends test lines and restarts the service to verify this behavior.

Check: `make lab-check NAME=shipper-exits-before-ready` (from the repo root, on your host).
