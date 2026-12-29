#!/usr/bin/env bash
# SPOILER: create an interleaved inventory with repeated rows and save its original digest.
set -euo pipefail
mkdir -p /srv/inventory /var/lib/inventory-fixture
# Stable pseudo-random category identifiers make the repeated prefixes realistic.
LC_ALL=C awk 'BEGIN {
  srand(8142)
  alphabet="abcdefghijklmnopqrstuvwxyz0123456789"
  for (g=1; g<=70; g++) {
    prefix[g]=""
    for (i=1; i<=100; i++) prefix[g]=prefix[g] substr(alphabet, int(rand()*36)+1, 1)
  }
  print "category,identifier,quantity"
  for (n=1; n<=80; n++)
    for (g=1; g<=70; g++) {
      row=sprintf("%s,item-%03d,%d", prefix[g], n, (g+n)%19)
      print row
      if (n%20==0) print row
    }
}' > /srv/inventory/export.csv
sha256sum /srv/inventory/export.csv > /var/lib/inventory-fixture/source.sha256
chown -R learner:learner /srv/inventory
