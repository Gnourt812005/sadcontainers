# proc-export-fixture-leak: worker counts out of date

**Level:** Medium · **Time:** 25m · **Tags:** linux-bash, python, systemd

The local worker monitor at `http://127.0.0.1:18762/` reports an unchanging worker count while completed jobs accumulate as zombies. The worker supervisor accepts jobs at `http://127.0.0.1:18761/`.

**Task:** restore accurate live-worker reporting and ensure the supervisor collects completed jobs. Keep both services running.

Check: `make lab-check NAME=proc-export-fixture-leak` (from the repo root, on your host).
