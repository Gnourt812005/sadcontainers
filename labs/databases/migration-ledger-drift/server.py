#!/usr/bin/env python3
import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs
import psycopg2
import pymysql


def connect(backend):
    if backend == 'postgres':
        return psycopg2.connect(host='postgres', user='inventory', password='inventory', dbname='inventory')
    if backend == 'maria':
        return pymysql.connect(host='maria', user='inventory', password='inventory', database='inventory')
    raise ValueError('unknown backend')


class Handler(BaseHTTPRequestHandler):
    def respond(self, status, value):
        body = json.dumps(value, separators=(',', ':')).encode()
        self.send_response(status)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def handle_request(self):
        try:
            url = urlparse(self.path)
            backend = parse_qs(url.query).get('backend', [''])[0]
            with connect(backend) as db:
                with db.cursor() as cur:
                    if self.command == 'GET' and url.path == '/products':
                        cur.execute('SELECT id, name, stock FROM products ORDER BY id')
                        result = [dict(id=r[0], name=r[1], stock=r[2]) for r in cur.fetchall()]
                    elif self.command == 'POST' and url.path == '/reservations':
                        data = json.loads(self.rfile.read(int(self.headers['Content-Length'])))
                        cur.execute('INSERT INTO reservations (id, product_id, quantity, expires_at) VALUES (%s, %s, %s, %s)',
                                    (data['id'], data['product_id'], data['quantity'], data['expires_at']))
                        db.commit()
                        result = {'id': data['id']}
                    elif self.command == 'GET' and url.path.startswith('/reservations/'):
                        reservation_id = url.path.rsplit('/', 1)[1]
                        cur.execute('SELECT id, product_id, quantity, expires_at FROM reservations WHERE id = %s', (reservation_id,))
                        row = cur.fetchone()
                        if not row:
                            return self.respond(404, {'error': 'not found'})
                        result = dict(id=row[0], product_id=row[1], quantity=row[2], expires_at=row[3].strftime('%Y-%m-%dT%H:%M:%S'))
                    else:
                        return self.respond(404, {'error': 'not found'})
            self.respond(200, result)
        except Exception as exc:
            print(str(exc), flush=True)
            self.respond(500, {'error': 'database request failed'})

    do_GET = handle_request
    do_POST = handle_request


ThreadingHTTPServer(('0.0.0.0', 8080), Handler).serve_forever()
