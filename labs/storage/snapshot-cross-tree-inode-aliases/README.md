# snapshot-cross-tree-inode-aliases: restore rehearsal blocked

**Level:** Medium · **Time:** 25m · **Tags:** linux-bash, linux-other

A restore rehearsal reports that the candidate backup under `/srv/backup/candidate` is not isolated from the active dataset at `/srv/records/live`.

**Task:** make every candidate file an independent regular file, with its existing bytes and paths intact. Preserve the live dataset and the recorded hard-link groups in `/srv/backup/archive`. The archive is not part of the candidate to be repaired.

Check: `make lab-check NAME=snapshot-cross-tree-inode-aliases` (from the repo root, on your host).
