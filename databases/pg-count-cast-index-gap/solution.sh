#!/usr/bin/env bash
# SPOILER: index the expression and state used by the existing API query.
set -euo pipefail
runuser -u postgres -- psql -X -v ON_ERROR_STOP=1 -d shipments <<'SQL'
CREATE INDEX shipments_tenant_text_state_idx ON shipments ((tenant_id::text), state);
ANALYZE shipments;
SQL
systemctl restart shipment-api.service
