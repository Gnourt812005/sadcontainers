# amqp-vhost-permission-binding: batches published, nothing arrives

**Level:** Hard · **Time:** 40m · **Tags:** applications, languages, docker, python, rabbitmq, podman

A small stack runs a RabbitMQ broker and a client container holding two Python
programs: a publisher (`/app/publisher.py`) and a consumer (`/app/consumer.py`).
The consumer should receive every message the publisher sends, but publishing a
batch does not get work to it.

Try it from your shell (the client container is `lab-amqp-vhost-permission-binding_client_1`):

    podman exec lab-amqp-vhost-permission-binding_client_1 python3 /app/publisher.py
    podman exec lab-amqp-vhost-permission-binding_client_1 python3 /app/consumer.py

**Task:** make the unchanged programs deliver work end to end through exchange
`shipping.events` into queue `shipping.work`, every message received exactly
once. Messages already waiting in the queue must not be lost, accounts must keep
their passwords, and delivery must survive a broker restart. Don't give the
publisher more access than it needs. Keep your fixes in the configuration, and
keep the programs themselves as they are.

The broker's management UI is on `http://127.0.0.1:8781/` (user `ops`, password
`ops-pass-4471`). Your shell is on the host, in a working copy of this stack;
the Compose project is `lab-amqp-vhost-permission-binding`.

Check: `make lab-check NAME=amqp-vhost-permission-binding` (from the repo root, on your host).
It publishes and restarts the broker, so it takes up to half a minute.
