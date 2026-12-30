#!/usr/bin/env bash
# SPOILER: apply metadata by symbolic name without extracting any file contents.
set -euo pipefail
python3 - <<'PY'
import grp
import os
import pwd
import tarfile

with tarfile.open('/var/backups/museum.tar') as archive:
    for entry in archive:
        path = '/srv/' + entry.name
        os.chown(path, pwd.getpwnam(entry.uname).pw_uid, grp.getgrnam(entry.gname).gr_gid)
        # Ownership changes can clear setgid, so restore the mode afterwards.
        os.chmod(path, entry.mode)
PY
