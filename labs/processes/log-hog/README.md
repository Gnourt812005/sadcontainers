# log-hog: a log that never stops growing

**Level:** Easy · **Time:** 10m · **Tags:** linux-bash, bash

`/var/log/syncd/activity.log` keeps growing and will fill the disk.
Nobody remembers what writes to it, and it is not needed any more.

**Task:** stop whatever is writing to it, for good. Do **not** delete the log file.

Check: `make lab-check NAME=log-hog` (from the repo root, on your host).
