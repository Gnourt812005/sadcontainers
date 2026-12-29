# fifo-stall: a message pipe that barely moves

**Level:** Easy · **Time:** 15m · **Tags:** linux-bash, bash, systemd

`beacon-feed` publishes numbered messages into a named pipe, and `beacon-sink`
reads them and appends them to `/var/lib/beacon/received.log`. The sink is meant to keep
up with the feed, but the received log grows only a few lines at a time, and
sometimes stops for a while.

**Task:** make `beacon-sink` keep up with `beacon-feed` again. Every message must
still arrive, in order. Keep `beacon-feed` running and do **not** edit or truncate
the received log.

Check: `make lab-check NAME=fifo-stall` (from the repo root, on your host).
