#!/usr/bin/env bash
# SPOILER: exclude local artifacts and ship only application code and production dependencies.
set -euo pipefail
: "${LAB_PROJECT:?runner must supply the compose project}"
cat > .dockerignore <<'EOF'
test-artifacts/
.git/
*.log
EOF
cat > Containerfile <<'EOF'
FROM localhost/parcel-build:local AS assemble
WORKDIR /build
COPY app/ ./app/
COPY production-deps/node_modules/ ./node_modules/

FROM localhost/parcel-runtime:local
WORKDIR /srv/parcel
COPY --from=assemble /build/ ./
CMD ["/usr/bin/node", "app/server.js"]
EOF
podman build --pull=never --network=none -t parcel-api:lean .
podman-compose -p "$LAB_PROJECT" up -d --no-build --force-recreate api
