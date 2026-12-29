#!/usr/bin/env python3
"""Publish a batch of persistent work messages through the configured exchange."""
import json
import os
import sys
import time

import pika


def main():
    batch = os.environ.get("BATCH") or "batch-%d" % int(time.time())
    count = int(os.environ.get("COUNT", "3"))
    creds = pika.PlainCredentials(os.environ["PUBLISHER_USER"], os.environ["PUBLISHER_PASSWORD"])
    params = pika.ConnectionParameters(
        host=os.environ["BROKER_HOST"],
        virtual_host=os.environ["PUBLISHER_VHOST"],
        credentials=creds,
        socket_timeout=5,
        blocked_connection_timeout=10,
    )
    try:
        conn = pika.BlockingConnection(params)
        ch = conn.channel()
        ch.confirm_delivery()
        for i in range(1, count + 1):
            ch.basic_publish(
                exchange=os.environ["EXCHANGE"],
                routing_key=os.environ["ROUTING_KEY"],
                body=json.dumps({"id": "%s-%d" % (batch, i)}),
                properties=pika.BasicProperties(delivery_mode=2, content_type="application/json"),
                mandatory=True,
            )
        conn.close()
    except Exception as exc:  # report the failure class and exit non-zero
        print("publish failed: %s: %s" % (type(exc).__name__, exc), file=sys.stderr)
        return 1
    print("published %d messages (%s)" % (count, batch))
    return 0


if __name__ == "__main__":
    sys.exit(main())
