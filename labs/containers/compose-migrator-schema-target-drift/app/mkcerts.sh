#!/usr/bin/env bash
# Writes root.pem, intermediate.pem, server.pem, server.key into $1.
set -euo pipefail
d=$1; t=$(mktemp -d); cd "$t"
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -keyout root.key -out "$d/root.pem" -days 1800 -subj '/CN=Booking Lab Root CA' 2>/dev/null
openssl req -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -keyout int.key -out int.csr -subj '/CN=Booking Lab Issuing CA' 2>/dev/null
printf 'basicConstraints=critical,CA:TRUE,pathlen:0\nkeyUsage=critical,keyCertSign,cRLSign\n' > int.ext
openssl x509 -req -in int.csr -CA "$d/root.pem" -CAkey root.key -CAcreateserial -out "$d/intermediate.pem" -days 1800 -extfile int.ext 2>/dev/null
openssl req -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -keyout "$d/server.key" -out leaf.csr -subj '/CN=booking.lab.test' 2>/dev/null
printf 'basicConstraints=CA:FALSE\nsubjectAltName=DNS:localhost,DNS:booking.lab.test,IP:127.0.0.1\nextendedKeyUsage=serverAuth\n' > leaf.ext
openssl x509 -req -in leaf.csr -CA "$d/intermediate.pem" -CAkey int.key -CAcreateserial -out "$d/server.pem" -days 700 -extfile leaf.ext 2>/dev/null
chmod 644 "$d"/*; rm -rf "$t"
