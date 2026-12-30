#!/usr/bin/env bash
# SPOILER: mount the token only for the authenticated build step.
set -euo pipefail
: "${LAB_PROJECT:?}"
cat > Containerfile <<'S'
FROM localhost/lab-image-fails-secret-audit-base:1
COPY fetch.sh token.sha256 bundle.tar.gz /tmp/build/
RUN --mount=type=secret,id=mirror cd /tmp/build && ./fetch.sh /run/secrets/mirror
CMD ["python3", "/opt/server.py"]
S
cat > build.sh <<'S'
#!/usr/bin/env bash
set -euo pipefail
podman build --no-cache --secret id=mirror,src=secrets/mirror-token -t localhost/lab-image-fails-secret-audit-app:release .
S
chmod +x build.sh
./build.sh >/dev/null
podman-compose -p "$LAB_PROJECT" up -d --force-recreate >/dev/null
