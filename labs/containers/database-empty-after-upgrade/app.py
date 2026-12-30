import json
import os
import secrets
import sqlite3
import sys
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


def connect(directory):
    os.makedirs(directory, exist_ok=True)
    db = sqlite3.connect(os.path.join(directory, 'inventory.sqlite3'))
    db.execute('CREATE TABLE IF NOT EXISTS items (id TEXT PRIMARY KEY, name TEXT NOT NULL, created TEXT NOT NULL)')
    return db


def records(db):
    return [dict(zip(('id', 'name', 'created'), row)) for row in
            db.execute('SELECT id, name, created FROM items ORDER BY id')]


if len(sys.argv) > 1:
    action, directory = sys.argv[1:3]
    with connect(directory) as db:
        if action == 'seed':
            for name in sys.argv[3:]:
                db.execute('INSERT INTO items VALUES (?, ?, ?)',
                           (secrets.token_hex(16), name, datetime.now(timezone.utc).isoformat()))
        elif action == 'dump':
            print(json.dumps(records(db), ensure_ascii=True, separators=(',', ':')))
    sys.exit(0)

DATA = '/data/current'
with connect(DATA):
    pass


class Handler(BaseHTTPRequestHandler):
    def respond(self, status, value):
        body = json.dumps(value, ensure_ascii=True, separators=(',', ':')).encode()
        self.send_response(status)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path != '/items':
            self.send_error(404)
            return
        with connect(DATA) as db:
            self.respond(200, records(db))

    def do_POST(self):
        if self.path != '/items':
            self.send_error(404)
            return
        try:
            length = int(self.headers.get('Content-Length', '0'))
            if not 0 < length <= 4096:
                raise ValueError()
            name = json.loads(self.rfile.read(length))['name']
            if not isinstance(name, str) or not 0 < len(name) <= 200:
                raise ValueError()
        except (ValueError, KeyError, TypeError):
            self.send_error(400)
            return
        item = {'id': secrets.token_hex(16), 'name': name,
                'created': datetime.now(timezone.utc).isoformat()}
        with connect(DATA) as db:
            db.execute('INSERT INTO items VALUES (?, ?, ?)', tuple(item.values()))
        self.respond(201, item)


ThreadingHTTPServer(('0.0.0.0', 8080), Handler).serve_forever()
