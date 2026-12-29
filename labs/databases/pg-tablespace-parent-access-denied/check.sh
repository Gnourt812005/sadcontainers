#!/usr/bin/env bash
# SPOILER: exercise real role sessions, restart durability, seeds, and privilege boundaries.
set -euo pipefail

verify_lab() {
    set -euo pipefail
    export PGCONNECT_TIMEOUT=1 PGOPTIONS='-c statement_timeout=1500 -c lock_timeout=1000'
    local challenge first second result
    challenge=$(cat /proc/sys/kernel/random/uuid)

    admin() { runuser -u postgres -- psql -XAt -v ON_ERROR_STOP=1 -d telemetry "$@"; }
    ingest() { runuser -u sample_ingest -- psql -XAt -v ON_ERROR_STOP=1 -d telemetry "$@"; }
    fail() { echo "$*"; exit 1; }

    systemctl is-active --quiet sample-ingest.service || fail 'The ingestion service is not running.'
    # These checks run on both sides of the restart: privilege escalation, PUBLIC
    # grants, ownership changes, and lost fixture rows must not masquerade as a fix.
    integrity() {
        result=$(ingest -c "SELECT current_user || ':' || session_user;") \
            || fail 'The ingestion account cannot connect to PostgreSQL.'
        [[ $result == sample_ingest:sample_ingest ]] || fail 'Ingestion must connect as its original database role.'
        result=$(admin <<'SQL'
SELECT
    (SELECT count(*) = 3 FROM public.samples WHERE source = 'fixture')
    AND (SELECT string_agg(id::text || ':' || payload, ',' ORDER BY id)
         FROM public.samples WHERE source = 'fixture') = '1:north:18.25,2:east:21.50,3:west:19.75'
    AND (SELECT count(*) = 3 FROM pg_roles
         WHERE rolname IN ('sample_ingest','sample_reader','sample_observer')
           AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole
           AND NOT rolreplication AND NOT rolbypassrls
           AND rolcanlogin = (rolname = 'sample_ingest'))
    AND NOT EXISTS (SELECT FROM pg_auth_members m JOIN pg_roles r ON r.oid = m.member
                    WHERE r.rolname IN ('sample_ingest','sample_reader','sample_observer'))
    AND (SELECT pg_get_userbyid(relowner) = 'postgres' FROM pg_class WHERE oid = 'public.samples'::regclass)
    AND (SELECT pg_get_userbyid(relowner) = 'postgres' FROM pg_class WHERE oid = 'public.samples_id_seq'::regclass)
    AND has_table_privilege('sample_reader', 'public.samples', 'SELECT')
    AND NOT has_table_privilege('sample_reader', 'public.samples', 'SELECT WITH GRANT OPTION')
    AND NOT has_any_column_privilege('sample_observer', 'public.samples', 'SELECT')
    AND NOT EXISTS (
        SELECT FROM (VALUES ('sample_reader'), ('sample_observer')) AS roles(name)
        CROSS JOIN (VALUES ('INSERT'), ('UPDATE'), ('DELETE'), ('TRUNCATE'), ('REFERENCES'), ('TRIGGER'), ('MAINTAIN')) AS privs(priv)
        WHERE has_table_privilege(name, 'public.samples', priv))
    AND NOT EXISTS (
        SELECT FROM (VALUES ('sample_reader'), ('sample_observer')) AS roles(name)
        CROSS JOIN (VALUES ('USAGE'), ('SELECT'), ('UPDATE')) AS privs(priv)
        WHERE has_sequence_privilege(name, 'public.samples_id_seq', priv))
    AND NOT EXISTS (
        SELECT FROM (VALUES ('sample_reader'), ('sample_observer')) AS roles(name)
        CROSS JOIN (VALUES ('INSERT'), ('UPDATE'), ('REFERENCES')) AS privs(priv)
        WHERE has_any_column_privilege(name, 'public.samples', priv))
    AND NOT EXISTS (
        SELECT FROM (VALUES ('sample_ingest'), ('sample_reader'), ('sample_observer')) AS roles(name)
        WHERE has_schema_privilege(name, 'public', 'CREATE')
           OR has_database_privilege(name, 'telemetry', 'CREATE')
           OR has_tablespace_privilege(name, 'sample_space', 'CREATE'));
SQL
        ) || fail 'Cannot inspect the original samples and role privileges.'
        [[ $result == t ]] || fail 'Seeded rows or unrelated role privileges changed, or ingestion was elevated.'
    }

    write_sample() {
        local suffix=$1
        result=$(ingest -c "INSERT INTO public.samples (source, payload) VALUES ('check', '$challenge-$suffix') RETURNING id;") \
            || fail 'The ingestion account cannot insert a sample with a generated identifier.'
        # psql emits the returned ID followed by its command tag.
        result=${result%%$'\n'*}
        [[ $result =~ ^[0-9]+$ ]] || fail 'The inserted sample did not return a generated identifier.'
    }
    read_sample() {
        local id=$1 suffix=$2
        result=$(ingest -c "SELECT payload FROM public.samples WHERE id = $id AND source = 'check';") \
            || fail 'The ingestion account cannot retrieve its stored sample.'
        [[ $result == "$challenge-$suffix" ]] || fail 'The stored sample is missing or incorrect.'
    }

    integrity
    write_sample before
    first=$result
    read_sample "$first" before
    timeout 5 systemctl restart postgresql@17-main || fail 'PostgreSQL did not restart successfully.'
    # systemctl waits for Debian's forking cluster unit to become ready.
    read_sample "$first" before
    write_sample after
    second=$result
    [[ $first != "$second" ]] || fail 'Generated sample identifiers were reused.'
    read_sample "$second" after
    integrity
    systemctl is-active --quiet sample-ingest.service || fail 'The ingestion service stopped.'
}

# Keep slow or wedged server repairs from hanging the lab runner. Errors from
# PostgreSQL are diagnostic material for the learner, not checker output.
if output=$(timeout 9 bash -c "$(declare -f verify_lab); verify_lab" 2>/dev/null); then
    exit 0
else
    echo "${output:-The database check timed out or could not complete.}"
    exit 1
fi
