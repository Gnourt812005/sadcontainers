# redis-replica-retired-upstream: updates missing from a replica

**Level:** Medium · **Time:** 25m · **Tags:** databases, redis, systemd

The Redis replica on port 7413 reports an established link, but changes made to the active primary on port 7412 do not reach it.

**Task:** Restore replication so new records, updates, and deletions on the active primary appear on the replica within four seconds, including after restarts. Keep authentication enabled and preserve the existing authoritative records. The retired instance must remain running.

Check: `make lab-check NAME=redis-replica-retired-upstream` (from the repo root, on your host).
