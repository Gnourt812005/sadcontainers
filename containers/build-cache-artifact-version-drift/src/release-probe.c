#include <arpa/inet.h>
#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <unistd.h>
#include "banner.h"

/* PID 1 needs an explicit handler for an orderly container stop. */
static void stop_server(int signal_number) {
    (void)signal_number;
    _exit(0);
}

int main(int argc, char **argv) {
    if (argc == 2 && strcmp(argv[1], "--version") == 0) {
        puts(RELEASE_VERSION);
        return 0;
    }
    signal(SIGPIPE, SIG_IGN);
    signal(SIGTERM, stop_server);
    signal(SIGINT, stop_server);
    int server = socket(AF_INET, SOCK_STREAM, 0);
    int reuse = 1;
    if (server < 0 || setsockopt(server, SOL_SOCKET, SO_REUSEADDR,
                               &reuse, sizeof(reuse)) < 0) return 1;
    struct sockaddr_in address = {
        .sin_family = AF_INET, .sin_port = htons(8080),
        .sin_addr.s_addr = htonl(INADDR_ANY)
    };
    if (bind(server, (struct sockaddr *)&address, sizeof(address)) < 0 ||
        listen(server, 32) < 0) return 1;
    for (;;) {
        int client = accept(server, NULL, NULL);
        if (client < 0) {
            if (errno == EINTR) continue;
            return 1;
        }
        struct timeval deadline = { .tv_sec = 1, .tv_usec = 0 };
        (void)setsockopt(client, SOL_SOCKET, SO_RCVTIMEO, &deadline, sizeof(deadline));
        char request[4096];
        if (read(client, request, sizeof(request)) > 0) {
            const char body[] = RELEASE_BANNER " " RELEASE_VERSION "\n";
            char response[1024];
            int length = snprintf(response, sizeof(response),
                "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\n"
                "Content-Length: %zu\r\nConnection: close\r\n\r\n%s",
                sizeof(body) - 1, body);
            int sent = 0;
            while (sent < length) {
                ssize_t n = write(client, response + sent, (size_t)(length - sent));
                if (n <= 0) break;
                sent += (int)n;
            }
        }
        close(client);
    }
}
