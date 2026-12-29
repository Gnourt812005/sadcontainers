# pg-relocated-data-owner-readonly: measurements no longer persist

**Level:** Medium · **Time:** 25m · **Tags:** databases, linux-bash, postgres, systemd

After a database-directory relocation, the local ingestion job cannot persist new measurements. Its database is `measurements`, its operating system and database account is `ingest`, and its data is in `public.readings`.

**Task:** restore ingestion so the account can insert and retrieve measurements that survive a database restart. Keep the existing measurements intact.

Check: `make lab-check NAME=pg-relocated-data-owner-readonly` (from the repo root, on your host).
