# pg-wont-listen: Postgres is up, but local clients get nothing

**Level:** Easy · **Time:** 15m · **Tags:** databases, postgres, systemd

The `shop` database should answer on this host. Since the machine crashed, the
app's local connections to it fail.

**Task:** make `shop` answer local connections for user `learner` again. Do **not**
drop or recreate the database or the cluster, and do not change the data.

Check: `make lab-check NAME=pg-wont-listen` (from the repo root, on your host).
