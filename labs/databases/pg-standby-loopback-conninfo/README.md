# pg-standby-loopback-conninfo: the missing ledger updates

**Level:** Medium · **Time:** 30m · **Tags:** databases, docker, postgres, podman

The `primary` database accepts ledger entries, but `standby` never shows new
records. Both services appear to be running. Their data lives in named volumes.

**Task:** restore continuous physical replication from `primary` to `standby`.
Keep the existing databases and volumes, and keep the standby read-only.
The repair must survive recreating both containers with their existing volumes.
The checker writes fresh records and recreates the services to verify this.

This is a stack lab: work from the host shell in the lab's working copy.

Check: `make lab-check NAME=pg-standby-loopback-conninfo` (from the repo root, on your host).
