# transient-revision-collector-inode-drift: an outdated delivery dashboard

**Level:** Hard · **Time:** 45m · **Tags:** linux-bash, bash, systemd, python

The local delivery dashboard at `http://127.0.0.1:9276/` reports obsolete
revisions while the delivery publisher continues publishing updates.
Operational documentation is in `/opt/delivery/README.md`.

**Task:** make the dashboard report every producer revision within one second,
without ever moving backwards. Keep the publisher's program and cadence intact.
Collection must recover after producer, collector, and lab-container restarts.

Check: `make lab-check NAME=transient-revision-collector-inode-drift` (from the repo root, on your host).
