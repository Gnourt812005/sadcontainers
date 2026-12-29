# writer-reload-retains-audit-handle: retiring a worker output

**Level:** Medium · **Time:** 25m · **Tags:** linux-bash, bash, python

The parcel writer still has `/var/log/parcel-writer/retired.log` open. Its output is being moved to `/var/log/parcel-writer/jobs.log` and `/var/log/parcel-writer/audit.log`.

**Task:** retire the old output without restarting the worker. Keep the existing worker running and ensure newly submitted jobs appear in both replacement files. Submit a job by appending one line to `/var/spool/parcel-writer/jobs.in`.

Check: `make lab-check NAME=writer-reload-retains-audit-handle` (from the repo root, on your host).
