#!/usr/bin/env bash
# SPOILER: exclude build inputs and caches from the delivered image.
set -euo pipefail
cat > Containerfile <<'S'
FROM localhost/labs-base:1 AS files
RUN mkdir -p /rootfs && for b in /bin/bash /bin/sh /bin/rm /bin/cat /usr/bin/stat /usr/bin/systemd-socket-activate; do \
      cp --parents "$b" /rootfs; \
      ldd "$b" | awk '/=> \/|^[[:space:]]*\// { for (i=1;i<=NF;i++) if ($i ~ /^\//) print $i }' | \
        while read -r lib; do cp --parents "$lib" /rootfs; done; \
    done && mkdir -p /rootfs/etc && printf 'guide:x:1000:1000:guide:/nonexistent:/bin/bash\n' > /rootfs/etc/passwd
FROM scratch
COPY --from=files /rootfs/ /
COPY inputs/site/ /srv/site/
COPY server.sh /server.sh
USER 1000:1000
EXPOSE 8080
ENTRYPOINT ["/usr/bin/systemd-socket-activate", "--listen=8080", "--accept", "--inetd", "/bin/bash", "/server.sh"]
S
podman build -t guide-web:release . >/dev/null
podman-compose -p "$LAB_PROJECT" up -d --force-recreate >/dev/null
