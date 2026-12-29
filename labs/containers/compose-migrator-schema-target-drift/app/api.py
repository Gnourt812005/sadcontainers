#!/usr/bin/env python3
"""Tiny booking API: POST /bookings, GET /bookings/<id>, GET /healthz."""
import json, os, sys, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import psycopg2

env = os.environ.get
REQUIRED = 2

def connect():
    return psycopg2.connect(host=env("DB_HOST", "db"), user=env("DB_USER", "booking"),
                            password=env("DB_PASSWORD", "booking"), dbname=env("DB_NAME", "booking"))

c = None
for _ in range(30):
    try:
        c = connect()
        break
    except psycopg2.OperationalError:
        time.sleep(1)
if c is None:
    sys.exit("database unavailable")

# The schema is checked once, at startup.
try:
    cur = c.cursor()
    cur.execute("select coalesce(max(version),0) from public.schema_migrations")
    ver = cur.fetchone()[0]
except Exception as e:
    sys.exit("schema ledger unreadable: %s" % e)
if ver < REQUIRED:
    sys.exit("schema is at version %d, need %d" % (ver, REQUIRED))
c.close()


class H(BaseHTTPRequestHandler):
    def send(self, code, obj=None):
        body = (json.dumps(obj, separators=(",", ":")) if obj is not None else "ok\n").encode()
        self.send_response(code)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path == "/healthz":
            return self.send(200)
        if self.path.startswith("/bookings/") and self.path[10:].isdigit():
            db = connect()
            cur = db.cursor()
            cur.execute("select id, guest, slot, party_size from booking.bookings where id=%s", (int(self.path[10:]),))
            r = cur.fetchone()
            db.close()
            if r:
                return self.send(200, dict(zip(("id", "guest", "slot", "party_size"), r)))
        self.send(404, {"error": "not found"})

    def do_POST(self):
        try:
            b = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))))
            guest = b["guest"]
        except Exception:
            return self.send(400, {"error": "bad request"})
        db = connect()
        cur = db.cursor()
        cur.execute("insert into booking.bookings(guest, slot, party_size) values (%s,%s,%s) returning id",
                    (guest, b.get("slot", ""), b.get("party_size", 1)))
        i = cur.fetchone()[0]
        db.commit()
        db.close()
        self.send(201, {"id": i, "guest": guest, "slot": b.get("slot", ""), "party_size": b.get("party_size", 1)})


ThreadingHTTPServer(("", 8080), H).serve_forever()
