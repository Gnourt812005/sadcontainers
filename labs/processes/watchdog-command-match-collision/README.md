# watchdog-command-match-collision: a queue that loses progress

**Level:** Medium · **Time:** 25m · **Tags:** linux-bash, systemd, bash

The dispatch queue worker repeatedly loses progress even though its service remains active. Its diagnostic companion is expected to remain running.

**Task:** restore steady job completion and ensure the worker automatically recovers if it stalls, including after a service restart.

Check: `make lab-check NAME=watchdog-command-match-collision` (from the repo root, on your host).
