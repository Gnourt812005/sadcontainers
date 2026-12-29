# service-library-search-shadowing: inconsistent badge services

**Level:** Medium · **Time:** 25m · **Tags:** languages, linux-bash, linux-other, python, systemd

Two managed badge applications are returning results from an unapproved library build even though the approved build is installed. The applications are `badge-front.service` and `badge-worker.service`, listening locally on ports 8671 and 8672.

**Task:** restore both applications to the approved library build. Both services must continue to answer their `/badge` endpoint correctly after a restart.

Check: `make lab-check NAME=service-library-search-shadowing` (from the repo root, on your host).
