# silent-cron-backup: a nightly backup that leaves no trace

**Level:** Easy · **Time:** 15m · **Tags:** linux-bash, bash, cron

The nightly backup has produced nothing for days. No error mail, no error in the logs,
and the cron daemon is running.

**Task:** make the nightly backup job produce a fresh archive in `/srv/backups/nightly`.
The job's own command must make it: do not write the archive by hand, and do not wait
for the schedule. Keep the job running as the account it already uses.

Check: `make lab-check NAME=silent-cron-backup` (from the repo root, on your host).
