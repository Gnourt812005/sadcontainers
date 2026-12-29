# avg-two-decimals: the average meter reading

**Level:** Easy · **Time:** 10m · **Tags:** linux-bash, bash

`/srv/meter/readings.csv` is the export from the meter on the roof. The reporting job needs one number from it: the average reading.

**Task:** write the average of the `reading` column to `~/answer.txt`, rounded to two decimals and written with exactly two decimals (for example `12.50`, not `12.5`). Leave the readings file as it is.

Check: `make lab-check NAME=avg-two-decimals` (from the repo root, on your host).
