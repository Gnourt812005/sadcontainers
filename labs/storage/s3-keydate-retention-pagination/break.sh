#!/usr/bin/env bash
# SPOILER: seed an S3-compatible archive with key dates and misleading modification dates.
set -euo pipefail
archive="${LAB_PROJECT}_archive_1"
podman exec -i "$archive" bash -c 'mkdir -p /srv/archive; cat > /srv/archive/server.py' <<'PY'
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlsplit, parse_qs, unquote, quote
from datetime import datetime
import base64, hashlib, json, os, threading, xml.etree.ElementTree as ET

root = '/srv/archive/objects'
os.makedirs(root, exist_ok=True)
lock = threading.RLock()
def path(key):
    return os.path.join(root, hashlib.sha256(key.encode()).hexdigest() + '.json')
def load(key):
    try:
        with open(path(key)) as f: return json.load(f)
    except FileNotFoundError: return None
def save(obj):
    with open(path(obj['key']), 'w') as f: json.dump(obj, f)
def etag(obj): return '"' + hashlib.md5(obj['body'].encode()).hexdigest() + '"'
for i in range(1020):
    date = ('2020/12/31', '2021/04/01', '2024/03/31', '2024/04/01')[i % 4]
    key = f'exports/{date}/batch-{i:04}.txt'
    save(dict(key=key, body=f'archive record {i}\n', metadata={'owner': f'team-{i % 7}', 'batch': str(i)}, storage='STANDARD'))
for i in range(300):
    key = f'exports/0000/01/01/reference-{i:04}.txt'
    save(dict(key=key, body=f'reference {i}\n', metadata={'owner': 'records'}, storage='STANDARD'))
for key in ('exports/notes.txt', 'exports/2023/02/30/invalid.txt', 'exports/2023/2/01/unpadded.txt', 'other/2020/01/01/keep.txt'):
    save(dict(key=key, body='unclassified: ' + key + '\n', metadata={'owner': 'records'}, storage='STANDARD'))

class Handler(BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'
    def log_message(self, *args): pass
    def reply(self, status, data=b'', headers=None):
        self.send_response(status)
        for k, v in (headers or {}).items(): self.send_header(k, v)
        self.send_header('Content-Length', str(len(data)))
        self.end_headers()
        if self.command != 'HEAD': self.wfile.write(data)
    def parse(self):
        u = urlsplit(self.path)
        parts = u.path.lstrip('/').split('/', 1)
        return (parts[0], unquote(parts[1]) if len(parts) > 1 else '', parse_qs(u.query))
    def do_GET(self):
        bucket, key, q = self.parse()
        if bucket != 'records': return self.reply(404)
        with lock:
            if key:
                obj = load(key)
                if obj is None: return self.reply(404)
                return self.reply(200, obj['body'].encode(), self.headers_for(obj))
            objects = []
            for name in os.listdir(root):
                with open(os.path.join(root, name)) as f: obj = json.load(f)
                if obj['key'].startswith(q.get('prefix', [''])[0]): objects.append(obj)
            objects.sort(key=lambda x: x['key'])
            token = q.get('continuation-token', [''])[0]
            if token: objects = [o for o in objects if o['key'] > token]
            limit = min(int(q.get('max-keys', ['1000'])[0]), 1000)
            page, more = objects[:limit], len(objects) > limit
            ns = 'http://s3.amazonaws.com/doc/2006-03-01/'
            result = ET.Element('ListBucketResult', xmlns=ns)
            for tag, value in [('Name', bucket), ('Prefix', q.get('prefix', [''])[0]), ('KeyCount', str(len(page))), ('MaxKeys', str(limit)), ('IsTruncated', str(more).lower())]: ET.SubElement(result, tag).text = value
            if more: ET.SubElement(result, 'NextContinuationToken').text = page[-1]['key']
            for obj in page:
                item = ET.SubElement(result, 'Contents')
                for tag, value in [('Key', obj['key']), ('LastModified', '2026-01-01T00:00:00.000Z'), ('ETag', etag(obj)), ('Size', str(len(obj['body'].encode()))), ('StorageClass', obj['storage'])]: ET.SubElement(item, tag).text = value
            return self.reply(200, ET.tostring(result, encoding='utf-8', xml_declaration=True), {'Content-Type': 'application/xml'})
    def headers_for(self, obj):
        h = {'ETag': etag(obj), 'Last-Modified': 'Thu, 01 Jan 2026 00:00:00 GMT', 'x-amz-storage-class': obj['storage']}
        h.update({'x-amz-meta-' + k: v for k, v in obj['metadata'].items()})
        return h
    def do_HEAD(self):
        bucket, key, _ = self.parse()
        with lock: obj = load(key) if bucket == 'records' else None
        if obj is None: return self.reply(404)
        self.send_response(200)
        for k, v in self.headers_for(obj).items(): self.send_header(k, v)
        self.send_header('Content-Length', str(len(obj['body'].encode())))
        self.end_headers()
    def do_DELETE(self):
        bucket, key, _ = self.parse()
        if bucket != 'records' or not key: return self.reply(404)
        with lock:
            try: os.unlink(path(key))
            except FileNotFoundError: pass
        return self.reply(204)
    def do_PUT(self):
        bucket, key, _ = self.parse()
        if bucket != 'records' or not key: return self.reply(404)
        source = self.headers.get('x-amz-copy-source')
        if not source: return self.reply(501)
        source = unquote(source).lstrip('/').split('?', 1)[0]
        if not source.startswith('records/'): return self.reply(404)
        with lock:
            obj = load(source[len('records/'):])
            if obj is None: return self.reply(404)
            obj['key'] = key
            obj['storage'] = self.headers.get('x-amz-storage-class', 'STANDARD')
            if self.headers.get('x-amz-metadata-directive', 'COPY').upper() == 'REPLACE':
                obj['metadata'] = {k[11:].lower(): v for k, v in self.headers.items() if k.lower().startswith('x-amz-meta-')}
            save(obj)
        data = ('<?xml version="1.0" encoding="UTF-8"?><CopyObjectResult xmlns="http://s3.amazonaws.com/doc/2006-03-01/"><LastModified>2026-01-01T00:00:00.000Z</LastModified><ETag>' + etag(obj) + '</ETag></CopyObjectResult>').encode()
        return self.reply(200, data, {'Content-Type': 'application/xml'})

ThreadingHTTPServer(('0.0.0.0', 9000), Handler).serve_forever()
PY
podman exec -d "$archive" python3 /srv/archive/server.py
for _ in $(seq 1 50); do
  if podman exec "${LAB_PROJECT}_inventory_1" curl -fsS http://archive:9000/records >/dev/null 2>&1; then exit 0; fi
  sleep 0.1
done
echo 'archive service did not start' >&2
exit 1
