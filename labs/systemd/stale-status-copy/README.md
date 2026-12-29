# stale-status-copy: a status copy that never catches up

**Level:** Easy · **Time:** 20m · **Tags:** linux-bash, systemd

`status-snapshot.service` is supposed to copy this host's status page into `/var/lib/status-snapshot/status.txt`.
Someone ran it, and the copy still shows an old status, even though the status page itself reports that everything is fine.

**Task:** make the job produce a copy that matches the status page served on this host. Do not write the file by hand.

Check: `make lab-check NAME=stale-status-copy` (from the repo root, on your host).
