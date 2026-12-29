# migration-ledger-drift: reservations fail after deployment

**Level:** Medium · **Time:** 30m · **Tags:** databases, mysql, postgres, podman, sql

The inventory API lists products, but reservation requests fail for both database backends. The deployment reports that its migrations are current.

**Task:** restore reservation creation and retrieval for both backends, including quantity and expiry, while preserving all existing inventory data. The API is at `http://127.0.0.1:8896`. Select a backend with `?backend=maria` or `?backend=postgres`. List products with `GET /products`, create a reservation with `POST /reservations` and JSON such as `{"id":"order-42","product_id":1,"quantity":2,"expires_at":"2030-04-05T12:00:00"}`, and retrieve it with `GET /reservations/order-42`.

Check: `make lab-check NAME=migration-ledger-drift` (from the repo root, on your host).
