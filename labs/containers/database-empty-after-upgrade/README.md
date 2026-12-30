# database-empty-after-upgrade: the missing seed catalogue

**Level:** Medium · **Time:** 30m · **Tags:** docker, podman, databases, sqlite

After last night's release, the seed inventory at `http://127.0.0.1:8943/items` is empty. The service is running and accepts new entries.

**Task:** restore all original catalogue entries, preserving every field exactly. New entries must survive a Compose down and up, and the original entries must remain unchanged through that cycle. Keep the service available at the same address, and don't delete any existing volume. To add an entry, send a JSON object such as `{"name":"Silver barley"}` in a POST to `/items`.

Your shell runs on the host in a working copy of the stack. The Compose project is `lab-database-empty-after-upgrade`.

Check: `make lab-check NAME=database-empty-after-upgrade` (from the repo root, on your host).
