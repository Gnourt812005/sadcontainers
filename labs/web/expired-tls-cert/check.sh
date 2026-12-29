#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
# Ask the running server what certificate it presents. Expired certificates
# still complete the handshake, so s_client returns the certificate either way.
cn=orders.lab.internal
cert=$(timeout 5 openssl s_client -connect 127.0.0.1:8443 -servername "$cn" </dev/null 2>/dev/null | openssl x509 2>/dev/null) \
  || cert=""
[[ -n $cert ]] || { echo "nothing answers TLS with a certificate on port 8443"; exit 1; }

printf '%s\n' "$cert" | openssl x509 -noout -checkend 0 >/dev/null \
  || { echo "the certificate the server presents has expired"; exit 1; }

# The subject must be the one the clients were configured with.
subj=$(printf '%s\n' "$cert" | openssl x509 -noout -subject -nameopt RFC2253)
[[ $subj == "subject=CN=orders.lab.internal" ]] \
  || { echo "the certificate subject changed: $subj"; exit 1; }
