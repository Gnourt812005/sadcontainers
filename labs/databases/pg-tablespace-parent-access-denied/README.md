# pg-tablespace-parent-access-denied: samples fail to land

**Level:** Hard · **Time:** 40m · **Tags:** databases, linux-bash, postgres, systemd

The `sample-ingest.service` worker connects to the local PostgreSQL database
`telemetry`, but incoming samples are not being stored reliably. Its database
account is `sample_ingest`; the destination is `public.samples`. The worker's
messages are available in the system journal.

**Task:** restore ingestion, including automatically generated sample identifiers.
It must work after PostgreSQL restarts. Preserve the existing sample rows and
the privileges of `sample_reader` (read only) and `sample_observer` (no table
access). Keep ingestion running as its existing, unprivileged database role.

Check: `make lab-check NAME=pg-tablespace-parent-access-denied` (from the repo root, on your host).
