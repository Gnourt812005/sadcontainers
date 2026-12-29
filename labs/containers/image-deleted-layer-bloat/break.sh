#!/usr/bin/env bash
# SPOILER: builds an image with removed build inputs and retained download caches.
set -euo pipefail
mkdir -p inputs/site inputs/cache
cat > inputs/site/index.html <<'S'
<!doctype html><html><head><link rel="stylesheet" href="/guide.css"></head><body><h1>Field guide</h1><p>Welcome to the operations guide.</p></body></html>
S
cat > inputs/site/guide.css <<'S'
body { max-width: 48rem; margin: 3rem auto; font-family: sans-serif; }
S
gzip -n -c inputs/site/index.html > inputs/site/index.html.gz
gzip -n -c inputs/site/guide.css > inputs/site/guide.css.gz
(cd inputs/site && sha256sum index.html guide.css index.html.gz guide.css.gz) > manifest.sha256
# The archive represents an offline build input; its uncompressed layer is large.
truncate -s 160M inputs/build-archive.tar
truncate -s 8M inputs/cache/packages.bin
cat > server.sh <<'S'
#!/bin/bash
IFS= read -r request || exit 0
path=${request#* }
path=${path%% *}
while IFS= read -r line && [[ $line != $'\r' && -n $line ]]; do :; done
[[ $path == / ]] && path=/index.html
case "$path" in /index.html|/guide.css|/index.html.gz|/guide.css.gz) ;; *) printf 'HTTP/1.0 404 Not Found\r\nContent-Length: 0\r\n\r\n'; exit 0 ;; esac
file=/srv/site$path
if [[ ! -f $file ]]; then printf 'HTTP/1.0 404 Not Found\r\nContent-Length: 0\r\n\r\n'; exit 0; fi
size=$(/usr/bin/stat -c %s "$file")
printf 'HTTP/1.0 200 OK\r\nContent-Length: %s\r\nConnection: close\r\n\r\n' "$size"
/bin/cat "$file"
S
cat > Containerfile <<'S'
FROM localhost/labs-base:1 AS files
RUN mkdir -p /rootfs && for b in /bin/bash /bin/sh /bin/rm /bin/cat /usr/bin/stat /usr/bin/systemd-socket-activate; do \
      cp --parents "$b" /rootfs; \
      ldd "$b" | awk '/=> \/|^[[:space:]]*\// { for (i=1;i<=NF;i++) if ($i ~ /^\//) print $i }' | \
        while read -r lib; do cp --parents "$lib" /rootfs; done; \
    done && mkdir -p /rootfs/etc && printf 'guide:x:1000:1000:guide:/nonexistent:/bin/bash\n' > /rootfs/etc/passwd
FROM scratch
COPY --from=files /rootfs/ /
COPY inputs/build-archive.tar /tmp/build-archive.tar
RUN rm /tmp/build-archive.tar
COPY inputs/cache/ /var/cache/guide/
COPY inputs/site/ /srv/site/
COPY server.sh /server.sh
USER 1000:1000
EXPOSE 8080
# The request handler consumes the accepted socket on stdin/stdout.
ENTRYPOINT ["/usr/bin/systemd-socket-activate", "--listen=8080", "--accept", "--inetd", "/bin/bash", "/server.sh"]
S
podman build -t guide-web:release . >/dev/null
cat > compose.yaml <<'S'
services:
  site:
    image: localhost/guide-web:release
    ports: ["127.0.0.1:8397:8080"]
    stop_signal: SIGKILL
    labels: ["io.github.platform-engineer.labs=1"]
  verifier:
    image: localhost/labs-base:1
    command: ["/bin/sleep", "infinity"]
    stop_signal: SIGKILL
    labels: ["io.github.platform-engineer.labs=1"]
S
podman-compose -p "$LAB_PROJECT" up -d --force-recreate >/dev/null
