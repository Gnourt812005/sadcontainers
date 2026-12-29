# mariadb-restore-orphan-definer: recover historical reporting

**Level:** Medium · **Time:** 35m · **Tags:** databases, mysql, sql, systemd

A database archive in `/srv/recovery/history.sql` cannot be imported with the available credentials. Historical reporting is unavailable. The expected results are in `/srv/recovery/summary.tsv`; reporting connection details are in `/etc/reporting.cnf`.

**Task:** restore the archive so the reporting account can query `history.region_summary` and obtain the expected results. Keep the neighboring `operations` database intact, retain normal database authentication, and ensure reporting still works after MariaDB restarts.

Check: `make lab-check NAME=mariadb-restore-orphan-definer` (from the repo root, on your host).
