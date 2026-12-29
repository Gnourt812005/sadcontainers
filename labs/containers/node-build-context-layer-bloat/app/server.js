const http = require('node:http');
const { lookup } = require('parcel-store');
const records = require('./records.json');

http.createServer((req, res) => {
  const url = new URL(req.url, 'http://localhost');
  res.setHeader('Content-Type', 'application/json');
  const challenge = url.searchParams.get('challenge');
  if (challenge) res.setHeader('X-Parcel-Challenge', challenge);
  if (url.pathname === '/health') {
    res.end(JSON.stringify({status: 'ok'}));
    return;
  }
  const match = /^\/lookup\/([A-Z0-9-]+)$/.exec(url.pathname);
  const record = match && lookup(records, match[1]);
  res.statusCode = record ? 200 : 404;
  res.end(JSON.stringify(record || {error: 'not found'}));
}).listen(8764, '0.0.0.0');
