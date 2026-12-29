# cleanup-pidfile-collision-dual-launchers: interrupted batch exports

**Level:** Hard · **Time:** 40m · **Tags:** linux-bash, linux-other, systemd, bash

Batch exports disappear during processing while routine maintenance reports success.
The input files and their manifest are in `/var/lib/parcel/input/`.
Start a batch with `sudo systemctl start parcel-export@trial.service`; its artifacts
belong in `/var/lib/parcel/exports/trial/`.

**Task:** make three consecutive exports finish with every artifact matching the
manifest, while both maintenance lanes (`current` and `archive`) keep running.
The repair must survive a container restart. Keep the exporter program unchanged.
Maintenance must still terminate a stalled worker within its configured deadline.
To request a stalled run, write a unique token into
`/run/parcel/maintenance/<lane>.stall`; remove that file afterward. Maintenance
records worker results in `/var/log/parcel/<lane>.log`.

Check: `make lab-check NAME=cleanup-pidfile-collision-dual-launchers` (from the repo root, on your host).
