# node-build-context-layer-bloat: a costly API release

**Level:** Medium · **Time:** 35m · **Tags:** languages, docker, node.js, podman

The parcel API responds normally, but its release image exceeds the shipping
budget and contains development files.

**Task:** build the local `parcel-api:lean` image below **180 MiB** and deploy it
as this project's `api` service on `127.0.0.1:8764`. Keep the API's behavior:
`/health` returns `{"status":"ok"}`; `/lookup/PK-104`, `/lookup/PK-218`, and
`/lookup/PK-309` return their seeded parcel records. Unknown parcel IDs return
HTTP 404. A `challenge` query parameter is echoed in the `X-Parcel-Challenge`
response header. Keep the supplied application, records, and dependency bundle.

You are in a disposable host-side work copy. The local images
`localhost/parcel-build:local` and `localhost/parcel-runtime:local` and the
`production-deps/` bundle are supplied for offline builds. Keep changes within
this work copy and this Compose project.

Check: `make lab-check NAME=node-build-context-layer-bloat` (from the repo root, on your host).
