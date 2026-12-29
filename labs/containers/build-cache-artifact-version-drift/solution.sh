#!/usr/bin/env bash
# SPOILER: validate compile inputs before cache reuse and package the current manifest.
set -euo pipefail
: "${LAB_PROJECT:?run through the lab runner}"

# Keep cached artifacts, but compare every local input before reusing them.
cat > Containerfile <<'BUILD'
FROM localhost/labs-base:1 AS compiler
RUN apt-get update && apt-get install -y --no-install-recommends gcc libc6-dev && rm -rf /var/lib/apt/lists/*
WORKDIR /src
COPY src/ src/
COPY deps/ deps/
COPY build.sh release.txt ./
RUN --mount=type=cache,id=release-probe-artifacts,target=/build-cache \
    set -eu; \
    sha256sum release.txt build.sh src/* deps/* > /tmp/release-inputs; \
    if [ ! -x /build-cache/release-probe ] || ! cmp -s /tmp/release-inputs /build-cache/inputs; then \
        bash ./build.sh /build-cache/release-probe; \
        cp /tmp/release-inputs /build-cache/inputs; \
    fi; \
    install -D /build-cache/release-probe /out/release-probe

FROM localhost/labs-base:1 AS application
COPY --from=compiler /out/release-probe /usr/local/bin/release-probe
COPY release.txt /opt/release-probe/release.txt
EXPOSE 8080
STOPSIGNAL SIGTERM
ENTRYPOINT ["/usr/local/bin/release-probe"]

FROM localhost/labs-base:1 AS proxy
RUN apt-get update && apt-get install -y --no-install-recommends nginx && rm -rf /var/lib/apt/lists/*
COPY proxy.conf /etc/nginx/nginx.conf
STOPSIGNAL SIGQUIT
ENTRYPOINT ["nginx", "-g", "daemon off;"]
BUILD
podman-compose -p "$LAB_PROJECT" build app
podman-compose -p "$LAB_PROJECT" up -d --no-build --force-recreate
