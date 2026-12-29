#!/usr/bin/env bash
# SPOILER: restore Unix line endings and allow the helper to execute.
set -euo pipefail
sed -i 's/\r$//' /opt/export-kit/bin/export-summary /opt/export-kit/bin/export-detail
chmod 755 /opt/export-kit/lib/render-export
