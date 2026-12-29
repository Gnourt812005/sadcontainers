# shell-crlf-helper-permission: export tools won't start

**Level:** Medium · **Time:** 20m · **Tags:** linux-bash, bash

The offline export kit in `/opt/export-kit` cannot launch its commands, even though the required interpreters are installed. The commands are normally run by the `exportop` account.

**Task:** restore direct execution of `/opt/export-kit/bin/export-summary` and `/opt/export-kit/bin/export-detail` as `exportop`. They should produce the supplied fixture results. Preserve the script contents recorded in `/opt/export-kit/scripts.sha256`.

Check: `make lab-check NAME=shell-crlf-helper-permission` (from the repo root, on your host).
