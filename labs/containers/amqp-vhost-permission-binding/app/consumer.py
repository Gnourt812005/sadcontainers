#!/usr/bin/env python3
"""Drain the work queue until it has been idle for IDLE seconds; log every id."""
import json
import os
import sys

import pika

LOG = "/var/lib/client/received.log"


def main():
    idle = float(os.environ.get("IDLE", "3"))
    creds = pika.PlainCredentials(os.environ["CONSUMER_USER"], os.environ["CONSUMER_PASSWORD"])
    params = pika.ConnectionParameters(
        host=os.environ["BROKER_HOST"],
        virtual_host=os.environ["CONSUMER_VHOST"],
        credentials=creds,
        socket_timeout=5,
    )
    try:
        conn = pika.BlockingConnection(params)
        ch = conn.channel()
        ch.basic_qos(prefetch_count=10)
        with open(LOG, "a") as log:
            for method, _props, body in ch.consume(os.environ["QUEUE"], inactivity_timeout=idle):
                if method is None:
                    break
                ident = json.loads(body)["id"]
                print(ident, flush=True)
                log.write(ident + "\n")
                log.flush()
                os.fsync(log.fileno())
                ch.basic_ack(method.delivery_tag)
        conn.close()
    except Exception as exc:
        print("consume failed: %s: %s" % (type(exc).__name__, exc), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
