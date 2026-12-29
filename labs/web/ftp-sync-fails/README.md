# ftp-sync-fails: the price list never arrives

**Level:** Easy · **Time:** 15m · **Tags:** linux-bash, bash, ftp, systemd

The shop API on this box is down: it needs a price list and has none.
A timer is meant to fetch the price list from the local FTP mirror at `ftp://127.0.0.1:2121` every 10 minutes, but the file never shows up.

**Task:** get the price list from the mirror into the shop's feed, and get the shop API running and healthy.
Do not write the price list yourself: it has to come from the mirror through the sync job.

Health URL: `http://127.0.0.1:8080/healthz` should answer `OK`.

Check: `make lab-check NAME=ftp-sync-fails` (from the repo root, on your host).
