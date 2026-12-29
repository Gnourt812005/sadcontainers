# json-capacity-revision-overcount: warehouse capacity audit

**Level:** Medium · **Time:** 25m · **Tags:** data-processing, json

A warehouse export has conflicting capacity records for its machines. The capacity export is `/srv/audit/capacity.json`; `/srv/audit/reservations.json` contains reserved slot counts by machine identifier. Each capacity record has an `id`, numeric `revision`, `enabled` flag, and `slots` count. Each reservation has a `machine_id` and a `slots` count.

**Task:** Write `/srv/audit/eligible-machines.json` as a JSON array of machine identifiers in lexical order, with no duplicates. Use only the highest revision for each machine, include only enabled machines, and subtract all reservations for that machine from its slots. Include machines with at least 45 unreserved slots; a machine with no reservations has zero reserved slots. Leave both input exports unchanged.

Check: `make lab-check NAME=json-capacity-revision-overcount` (from the repo root, on your host).
