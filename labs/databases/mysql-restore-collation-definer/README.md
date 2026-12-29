# mysql-restore-collation-definer: restore the reporting databases

**Level:** Medium · **Time:** 30m · **Tags:** databases, mysql, sql

An archived backup at `/srv/restore/reporting-backup.tar.gz` fails to import on the reporting server. The reporting views also need to be usable after the restore. `/srv/restore/table-manifest.txt` describes the expected tables and records.

**Task:** restore the `dispatch` and `billing` databases from the archive. The reporting views must return the archived records and totals. The local reporting account is `report_reader` with password `report-local`.

Check: `make lab-check NAME=mysql-restore-collation-definer` (from the repo root, on your host).
