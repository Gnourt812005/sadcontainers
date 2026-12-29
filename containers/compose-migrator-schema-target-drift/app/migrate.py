#!/usr/bin/env python3
"""Apply /migrations/*.sql to one database; record version + checksum in public.schema_migrations."""
import glob, hashlib, os, sys, time
import psycopg2

env = os.environ.get
conn = None
for _ in range(40):
    try:
        conn = psycopg2.connect(host=env("DB_HOST", "db"), user=env("DB_USER", "booking"),
                                password=env("DB_PASSWORD", "booking"), dbname=env("MIGRATE_DB", "booking"))
        break
    except psycopg2.OperationalError as e:
        print("waiting for database:", e, flush=True)
        time.sleep(1)
if conn is None:
    sys.exit("giving up")

cur = conn.cursor()
cur.execute("select current_database()")
print("connected, target database=%s" % cur.fetchone()[0], flush=True)
cur.execute("""create table if not exists public.schema_migrations (
    version int primary key, checksum text not null, applied_at timestamptz not null default now())""")
conn.commit()

time.sleep(3)  # stands in for a slow, lock-heavy migration

for f in sorted(glob.glob("/migrations/*.sql")):
    base = os.path.basename(f)
    ver = int(base.split("_")[0])
    body = open(f).read()
    cs = hashlib.sha256(body.encode()).hexdigest()
    cur.execute("select checksum from public.schema_migrations where version=%s", (ver,))
    row = cur.fetchone()
    if row:
        if row[0] != cs:
            sys.exit("migration %s was changed after it was applied" % base)
        print("skip %s (already applied)" % base, flush=True)
        continue
    try:
        cur.execute(body)
        cur.execute("insert into public.schema_migrations(version, checksum) values (%s,%s)", (ver, cs))
        conn.commit()
    except Exception as e:
        sys.exit("apply %s: %s" % (base, e))
    print("applied", base, flush=True)
print("migrations complete", flush=True)
