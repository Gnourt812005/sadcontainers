#!/usr/bin/env bash
# SPOILER: expose the token in both a filesystem layer and build history.
set -euo pipefail
: "${LAB_PROJECT:?}"
mkdir -p secrets bundle
od -An -N32 -tx1 /dev/urandom | tr -d ' \n' > secrets/mirror-token
printf '\n' >> secrets/mirror-token
sha256sum secrets/mirror-token | cut -d ' ' -f1 > token.sha256
printf 'release-%s\n' "$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')" > bundle/payload.txt
tar -C bundle -czf bundle.tar.gz payload.txt
podman exec -i "${LAB_PROJECT}_audit_1" sh -c 'cat > /state/mirror-token' < secrets/mirror-token
podman exec -i "${LAB_PROJECT}_audit_1" sh -c 'cat > /state/payload' < bundle/payload.txt
cat > fetch.sh <<'S'
#!/usr/bin/env bash
set -euo pipefail
printf '%s  %s\n' "$(cat token.sha256)" "$1" | sha256sum -c - >/dev/null
mkdir -p /opt/bundle
tar -xzf bundle.tar.gz -C /opt/bundle
S
cat > Containerfile <<'S'
FROM localhost/lab-image-fails-secret-audit-base:1
ARG MIRROR_TOKEN
COPY secrets/mirror-token /tmp/mirror-token
COPY fetch.sh token.sha256 bundle.tar.gz /tmp/build/
RUN cd /tmp/build && printf '%s' "$MIRROR_TOKEN" >/dev/null && ./fetch.sh /tmp/mirror-token
RUN rm -f /tmp/mirror-token
CMD ["python3", "/opt/server.py"]
S
cat > build.sh <<'S'
#!/usr/bin/env bash
set -euo pipefail
podman build --no-cache --build-arg "MIRROR_TOKEN=$(cat secrets/mirror-token)" -t localhost/lab-image-fails-secret-audit-app:release .
S
cat > audit.sh <<'S'
#!/usr/bin/env bash
set -euo pipefail
: "${LAB_PROJECT:?}"
podman save localhost/lab-image-fails-secret-audit-app:release | podman exec -i "${LAB_PROJECT}_audit_1" python3 /opt/audit.py
S
chmod +x fetch.sh build.sh audit.sh
./build.sh >/dev/null
podman-compose -p "$LAB_PROJECT" up -d --force-recreate >/dev/null
# Restore the independent reference after recreating the audit service.
for attempt in {1..40}; do
  if podman exec "${LAB_PROJECT}_audit_1" true >/dev/null 2>&1; then break; fi
  sleep 0.25
done
podman exec -i "${LAB_PROJECT}_audit_1" sh -c 'cat > /state/mirror-token' < secrets/mirror-token
podman exec -i "${LAB_PROJECT}_audit_1" sh -c 'cat > /state/payload' < bundle/payload.txt
