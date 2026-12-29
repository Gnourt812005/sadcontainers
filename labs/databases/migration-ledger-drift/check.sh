#!/usr/bin/env bash
# SPOILER: exercise writes and reads through the API and independently inspect both databases.
set -euo pipefail
fail() { echo "$*"; exit 1; }
api="${LAB_PROJECT}_api_1"
pg="${LAB_PROJECT}_postgres_1"
my="${LAB_PROJECT}_maria_1"
id="check-$(date +%s%N)-$$"
expected='[{"id":1,"name":"brass valve","stock":35},{"id":2,"name":"ceramic seal","stock":18},{"id":3,"name":"steel coupling","stock":42}]'
for backend in maria postgres; do
  products=$(podman exec "$api" curl -fsS "http://localhost:8080/products?backend=$backend") || fail "$backend products are unavailable"
  [[ $products == "$expected" ]] || fail "$backend inventory has changed"
  payload="{\"id\":\"$id\",\"product_id\":2,\"quantity\":7,\"expires_at\":\"2031-06-17T14:23:11\"}"
  podman exec "$api" curl -fsS -X POST -H 'Content-Type: application/json' -d "$payload" "http://localhost:8080/reservations?backend=$backend" >/dev/null || fail "$backend reservation creation failed"
  result=$(podman exec "$api" curl -fsS "http://localhost:8080/reservations/$id?backend=$backend") || fail "$backend reservation retrieval failed"
  [[ $result == "$payload" ]] || fail "$backend reservation fields differ"
done
# Query the actual databases so a canned HTTP response cannot satisfy the check.
pgproducts=$(podman exec "$pg" runuser -u postgres -- psql -X -A -t -d inventory -c "SELECT id || '|' || name || '|' || stock FROM products ORDER BY id") || fail 'PostgreSQL inventory is unavailable'
myproducts=$(podman exec "$my" mariadb -N -B inventory -e "SELECT CONCAT(id,'|',name,'|',stock) FROM products ORDER BY id") || fail 'MariaDB inventory is unavailable'
seed=$'1|brass valve|35\n2|ceramic seal|18\n3|steel coupling|42'
[[ $pgproducts == "$seed" && $myproducts == "$seed" ]] || fail 'database inventory has changed'
pgrow=$(podman exec "$pg" runuser -u postgres -- psql -X -A -t -d inventory -c "SELECT id || '|' || product_id || '|' || quantity || '|' || to_char(expires_at,'YYYY-MM-DD\"T\"HH24:MI:SS') FROM public.reservations WHERE id='$id'") || fail 'PostgreSQL reservation is missing'
myrow=$(podman exec "$my" mariadb -N -B inventory -e "SELECT CONCAT(id,'|',product_id,'|',quantity,'|',DATE_FORMAT(expires_at,'%Y-%m-%dT%H:%i:%s')) FROM reservations WHERE id='$id'") || fail 'MariaDB reservation is missing'
[[ $pgrow == "$id|2|7|2031-06-17T14:23:11" && $myrow == "$pgrow" ]] || fail 'database reservation fields differ'
echo 'Both backends preserve inventory and store reservations.'
