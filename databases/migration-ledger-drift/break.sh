#!/usr/bin/env bash
# SPOILER: seed two databases with different migration drift.
set -euo pipefail
pg="${LAB_PROJECT}_postgres_1"
my="${LAB_PROJECT}_maria_1"
# Package-enabled services may already be running when the container boots.
# Restart to apply the network configuration even in that case.
podman exec "$pg" bash -ec "echo \"listen_addresses = '*'\" >> /etc/postgresql/17/main/postgresql.conf; echo 'host all all 0.0.0.0/0 scram-sha-256' >> /etc/postgresql/17/main/pg_hba.conf; systemctl restart postgresql@17-main"
podman exec "$my" bash -ec "printf '[mysqld]\nbind-address = 0.0.0.0\n' > /etc/mysql/mariadb.conf.d/99-inventory.cnf; systemctl restart mariadb"
podman exec -i "$pg" runuser -u postgres -- psql -v ON_ERROR_STOP=1 <<'SQL'
CREATE USER inventory WITH PASSWORD 'inventory';
CREATE DATABASE inventory OWNER inventory;
SQL
podman exec -i "$pg" runuser -u postgres -- psql -v ON_ERROR_STOP=1 -d inventory <<'SQL'
CREATE TABLE products (id integer PRIMARY KEY, name text NOT NULL, stock integer NOT NULL);
INSERT INTO products VALUES (1,'brass valve',35),(2,'ceramic seal',18),(3,'steel coupling',42);
CREATE TABLE schema_migrations (version varchar(30) PRIMARY KEY);
INSERT INTO schema_migrations VALUES ('001_products'),('002_reservations');
CREATE SCHEMA maintenance AUTHORIZATION inventory;
CREATE TABLE maintenance.reservations (id varchar(80) PRIMARY KEY, product_id integer NOT NULL REFERENCES public.products(id), quantity integer NOT NULL CHECK (quantity > 0), expires_at timestamp NOT NULL);
ALTER TABLE products OWNER TO inventory;
ALTER TABLE schema_migrations OWNER TO inventory;
ALTER TABLE maintenance.reservations OWNER TO inventory;
SQL
podman exec -i "$my" mariadb <<'SQL'
CREATE DATABASE inventory;
CREATE USER 'inventory'@'%' IDENTIFIED BY 'inventory';
GRANT ALL PRIVILEGES ON inventory.* TO 'inventory'@'%';
USE inventory;
CREATE TABLE products (id integer PRIMARY KEY, name varchar(100) NOT NULL, stock integer NOT NULL);
INSERT INTO products VALUES (1,'brass valve',35),(2,'ceramic seal',18),(3,'steel coupling',42);
CREATE TABLE schema_migrations (version varchar(30) PRIMARY KEY);
INSERT INTO schema_migrations VALUES ('001_products'),('002_reservations');
SQL
# Keep the migration definitions available for comparison with the live schema.
for container in "$pg" "$my"; do
  podman exec "$container" mkdir -p /srv/inventory/migrations
 done
podman exec -i "$pg" bash -c 'cat > /srv/inventory/migrations/002_reservations.sql' <<'SQL'
CREATE TABLE reservations (id varchar(80) PRIMARY KEY, product_id integer NOT NULL REFERENCES products(id), quantity integer NOT NULL CHECK (quantity > 0), expires_at timestamp NOT NULL);
SQL
podman exec -i "$my" bash -c 'cat > /srv/inventory/migrations/002_reservations.sql' <<'SQL'
CREATE TABLE reservations (id varchar(80) PRIMARY KEY, product_id integer NOT NULL, quantity integer NOT NULL CHECK (quantity > 0), expires_at datetime NOT NULL, FOREIGN KEY (product_id) REFERENCES products(id));
SQL
# The intended fault affects reservations only; reject unrelated API outages.
for backend in maria postgres; do
  ready=false
  for attempt in {1..8}; do
    if podman exec "${LAB_PROJECT}_api_1" curl --connect-timeout 1 --max-time 2 -fsS "http://localhost:8080/products?backend=$backend" >/dev/null 2>&1; then
      ready=true
      break
    fi
    sleep 0.25
  done
  if [[ $ready != true ]]; then
    echo "$backend product endpoint failed during setup" >&2
    podman logs --tail 20 "${LAB_PROJECT}_api_1" >&2
    exit 1
  fi
done
