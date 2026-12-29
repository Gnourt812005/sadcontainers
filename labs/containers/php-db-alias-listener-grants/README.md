# php-db-alias-listener-grants: inventory API cannot reach its stock

**Level:** Hard · **Time:** 40m · **Tags:** languages, docker, php, mysql, podman

A small PHP inventory API is published at `http://127.0.0.1:9267/`. It should list
stock (`GET /items`), record adjustments (`POST /adjustments` with JSON `sku`,
`delta`, `note`) and return one (`GET /adjustments/<id>`). Requests fail even
though the database container is running.

**Task:** make the API read the seeded inventory, create new adjustments and
retrieve them again, including after the stack is recreated (`podman-compose
down` then `up -d`, volumes kept). Existing records must stay intact, database
authentication must stay enabled, and the application source must not change.

Your shell runs on the host, in a working copy of this stack. The Compose
project is `lab-php-db-alias-listener-grants`; services are `api` and `db`.

Check: `make lab-check NAME=php-db-alias-listener-grants` (from the repo root, on your host).
