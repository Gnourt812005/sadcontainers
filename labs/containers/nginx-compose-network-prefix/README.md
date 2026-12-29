# nginx-compose-network-prefix: a gateway with missing routes

**Level:** Medium · **Time:** 25m · **Tags:** docker, nginx, web-servers, podman

The gateway at `http://127.0.0.1:8527/` serves its landing page, but
`/catalog/items` and `/pricing/current` fail. This stack runs locally; your
shell is on the host in its working directory.

**Task:** restore both routes through port 8527. The catalog must return
`{"items":[{"sku":"field-kit","stock":18}],"probe":""}` and pricing must return
`{"sku":"field-kit","currency":"USD","amount":37,"probe":""}`.
Keep the upstream services and their responses intact, and make the repair
survive recreation of the gateway.

Check: `make lab-check NAME=nginx-compose-network-prefix` (from the repo root, on your host).
The check recreates the gateway before testing requests.
