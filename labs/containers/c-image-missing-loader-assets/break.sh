#!/usr/bin/env bash
# SPOILER: creates a multi-stage build missing the loader, libraries and startup page.
set -euo pipefail
: "${LAB_PROJECT:?Run through the lab runner}"

mkdir -p release
cat > release/page.txt <<'PAGE'
Harbor release 2026.12
Channel: stable
PAGE
cat > release/main.c <<'C'
#include <arpa/inet.h>
#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>

static int send_all(int fd, const char *s, size_t n) {
    while (n) {
        ssize_t k = send(fd, s, n, 0);
        if (k < 0 && errno == EINTR) continue;
        if (k <= 0) return -1;
        s += k;
        n -= (size_t)k;
    }
    return 0;
}

int main(void) {
    char page[4096], request[2048], header[256];
    FILE *f = fopen("/usr/share/release/page.txt", "r");
    if (!f) { perror("release page"); return 1; }
    size_t size = fread(page, 1, sizeof(page), f);
    if (ferror(f) || !size) { fclose(f); return 1; }
    fclose(f);
    signal(SIGPIPE, SIG_IGN);
    int sock = socket(AF_INET, SOCK_STREAM, 0), yes = 1;
    if (sock < 0) { perror("socket"); return 1; }
    setsockopt(sock, SOL_SOCKET, SO_REUSEADDR, &yes, sizeof(yes));
    struct sockaddr_in addr = { .sin_family = AF_INET,
        .sin_port = htons(8471), .sin_addr.s_addr = htonl(INADDR_ANY) };
    if (bind(sock, (struct sockaddr *)&addr, sizeof(addr)) || listen(sock, 16)) {
        perror("listen"); return 1;
    }
    for (;;) {
        int fd = accept(sock, NULL, NULL);
        if (fd < 0) { if (errno == EINTR) continue; return 1; }
        ssize_t n = recv(fd, request, sizeof(request) - 1, 0);
        if (n > 0) {
            int len = snprintf(header, sizeof(header),
                "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\n"
                "Content-Length: %zu\r\nConnection: close\r\n\r\n", size);
            if (!send_all(fd, header, (size_t)len)) send_all(fd, page, size);
        }
        close(fd);
    }
}
C
cat > release/Containerfile <<'BUILD'
FROM localhost/c-image-missing-loader-assets-tools:1 AS build
WORKDIR /build
COPY main.c page.txt ./
RUN gcc -O2 -Wall -Wextra -o release-httpd main.c

FROM scratch
COPY --from=build /build/release-httpd /usr/local/bin/release-httpd
EXPOSE 8471
ENTRYPOINT ["/usr/local/bin/release-httpd"]
BUILD
cat >> compose.yaml <<'COMPOSE'
  app:
    image: localhost/c-image-missing-loader-assets-app:1
    build:
      context: ./release
      dockerfile: Containerfile
    ports: ["127.0.0.1:8871:8471"]
    labels: ["io.github.platform-engineer.labs=1"]
COMPOSE

podman-compose -p "$LAB_PROJECT" build app
# A failed start is the incident; a successful build is required above.
podman-compose -p "$LAB_PROJECT" up -d --no-deps app || true
