# stale-health: a health log that stopped updating

**Level:** Easy · **Time:** 15m · **Tags:** linux-bash, bash, systemd

`/var/log/healthd/status.log` should get a fresh `OK` line every few seconds from the
health check. It has not changed for a long time.

**Task:** make the health check write `OK` lines to the log again, on its own.
Do **not** write lines to the log by hand.

Check: `make lab-check NAME=stale-health` (from the repo root, on your host).
