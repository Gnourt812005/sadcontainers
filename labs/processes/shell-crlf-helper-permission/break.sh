#!/usr/bin/env bash
# SPOILER: introduce damaged line endings and a non-executable helper.
set -euo pipefail

useradd --create-home --shell /bin/bash exportop
mkdir -p /opt/export-kit/bin /opt/export-kit/lib /opt/export-kit/fixtures
cat > /opt/export-kit/bin/export-summary <<'SCRIPT'
#!/bin/bash
set -eu
exec /opt/export-kit/lib/render-export summary
SCRIPT
cat > /opt/export-kit/bin/export-detail <<'SCRIPT'
#!/bin/bash
set -eu
exec /opt/export-kit/lib/render-export detail
SCRIPT
cat > /opt/export-kit/lib/render-export <<'SCRIPT'
#!/bin/bash
set -eu
case "${1:-}" in
  summary|detail) cat "/opt/export-kit/fixtures/$1.txt" ;;
  *) echo 'usage: render-export summary|detail' >&2; exit 2 ;;
esac
SCRIPT
cat > /opt/export-kit/fixtures/summary.txt <<'DATA'
Export summary: 3 records
DATA
cat > /opt/export-kit/fixtures/detail.txt <<'DATA'
A17,ready
B24,held
C31,ready
DATA
# Record the intended LF-only contents before simulating a transfer from Windows.
(cd /opt/export-kit && sha256sum bin/export-summary bin/export-detail lib/render-export > scripts.sha256)
for script in /opt/export-kit/bin/export-summary /opt/export-kit/bin/export-detail; do
  sed -i 's/$/\r/' "$script"
done
chmod 755 /opt/export-kit/bin/export-summary /opt/export-kit/bin/export-detail
chmod 644 /opt/export-kit/lib/render-export
