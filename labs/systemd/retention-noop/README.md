# retention-noop: a cleanup job that runs and removes nothing

**Level:** Easy · **Time:** 15m · **Tags:** linux-bash, bash, systemd

`prune-outbox.service` runs and reports success every time, yet old reports
are still sitting in `/srv/reports/outbox/`.

**Task:** make `systemctl start prune-outbox.service` delete the files in
`/srv/reports/outbox/` that are older than 10 days, and keep the newer ones.
Do not delete the directory, rename the unit, or change the 7-day window.

Check: `make lab-check NAME=retention-noop` (from the repo root, on your host).
