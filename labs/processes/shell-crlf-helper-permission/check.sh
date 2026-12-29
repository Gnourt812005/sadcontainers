#!/usr/bin/env bash
# SPOILER: require the original scripts and direct execution by the operator.
set -euo pipefail
fail() { echo "$1"; exit 1; }
cd /opt/export-kit || fail 'export kit is missing'
# Pin the manifest too, so replacing scripts and updating their hashes is insufficient.
printf '%s  %s\n' '2c16193cd8c961b26f6f0a5fcf08bf1a3e621a28d421e5f161e2d9ff2e1bceb9' scripts.sha256 | sha256sum -c --status || fail 'script manifest has changed'
sha256sum -c --status scripts.sha256 || fail 'script contents do not match the manifest'
summary=$(timeout 3 sudo -u exportop -- /opt/export-kit/bin/export-summary 2>/dev/null) || fail 'summary command cannot execute as exportop'
[[ $summary == 'Export summary: 3 records' ]] || fail 'summary output is incorrect'
detail=$(timeout 3 sudo -u exportop -- /opt/export-kit/bin/export-detail 2>/dev/null) || fail 'detail command cannot execute as exportop'
[[ $detail == $'A17,ready\nB24,held\nC31,ready' ]] || fail 'detail output is incorrect'
