# expired-tls-cert: the HTTPS certificate ran out

**Level:** Easy · **Time:** 15m · **Tags:** linux-bash, nginx, ssl, web-servers

The internal `orders` service answers HTTPS on port 8443 of this host (nginx).
Clients now refuse its certificate: it has expired. Nobody has touched the
server since it was set up.

**Task:** make the server present a valid certificate again. Keep the same
subject name (`orders.lab.internal`), because clients address the service by it.
Do not change the port.

Check: `make lab-check NAME=expired-tls-cert` (from the repo root, on your host).
