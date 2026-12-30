# restored-service-loses-access: bookings after a disk swap

**Level:** Medium · **Time:** 30m · **Tags:** linux-bash, tar, systemd

After a disk swap, `/srv/museum` was restored from
`/var/backups/museum.tar`. `museum-booking.service` starts, but requests to
`http://127.0.0.1:8864/` cannot save bookings. The nightly account
`museum-audit` also cannot read `/srv/museum/audit/daily.csv`.

**Task:** restore every archived path's type, owner and group **by name**, and
its exact mode, including special mode bits. Keep the backup archive unchanged.
Preserve the ledger's existing records in order, including `B402,3` and
`B403,2`, which were booked after the restore. Keep the ledger usable for
additional bookings.

Leave `museum-booking.service` running as `museum-booking`, able to save a
fresh booking through its HTTP endpoint (POST a line such as `B404,2`).
The `museum-audit` account must be able to list its audit folder and read
`daily.csv` with its original contents.

Check: `make lab-check NAME=restored-service-loses-access` (from the repo root, on your host).
