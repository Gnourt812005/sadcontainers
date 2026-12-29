# package-postinst-state-denied: stalled spool processing

**Level:** Medium · **Time:** 25m · **Tags:** packages, systemd

The packaged `parcel-spool` processor is unconfigured and queued files are no longer being handled. An offline package is available in `/opt/parcel-packages/`.

**Task:** restore the package and processing service. It must remain enabled and process files after a container restart. Preserve the package database and the packaged service unit.

Check: `make lab-check NAME=package-postinst-state-denied` (from the repo root, on your host).
