#!/usr/bin/env bash
# SPOILER: use the supplied Debian runtime and install the page into the final stage.
set -euo pipefail
: "${LAB_PROJECT:?Run through the lab runner}"
sed -i 's/^FROM scratch$/FROM localhost\/labs-base:1/' release/Containerfile
sed -i '/^EXPOSE 8471/i COPY --from=build /build/page.txt /usr/share/release/page.txt' release/Containerfile
podman-compose -p "$LAB_PROJECT" up -d --build --no-deps app
