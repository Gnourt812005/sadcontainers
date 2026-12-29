#!/usr/bin/env bash
# SPOILER: create roster and membership exports whose records require a distinct union.
set -euo pipefail

mkdir -p /srv/access-review
# Shuffle the records so their input order does not determine the answer.
shuf > /srv/access-review/roster.csv <<'DATA'
alex,ops
bea,finance
cora,platform
dev,platform
eli,support
farah,finance
gus,ops
hana,support
ivan,platform
DATA
shuf > /srv/access-review/memberships.csv <<'DATA'
release,alex
audit,alex
audit,alex
finance,bea
release,bea
release,bea
platform,cora
support,cora
release,dev
audit,dev
release,dev
support,eli
ops,eli
ops,farah
release,farah
audit,farah
ops,gus
ops,gus
finance,hana
release,hana
platform,ivan
platform,ivan
release,ivan
release,visitor
audit,visitor
ops,visitor
DATA
# Learners need to create or replace the review output themselves.
rm -f /srv/access-review/group-overlap.txt
