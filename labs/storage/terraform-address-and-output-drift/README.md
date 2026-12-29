# terraform-address-and-output-drift: service inventory publication

**Level:** Medium · **Time:** 25m · **Tags:** infrastructure-as-code, terraform

The offline project at `/srv/service-inventory` fails validation after a maintenance
change. Its published `/var/lib/lab-inventory/services.json` is also out of date.
The approved inventory is `/srv/service-inventory/inventory-manifest.json`.
The CLI, provider, and modules are already available locally; no network is needed.

**Task:** repair the project and apply it so the published document matches the
approved manifest and a subsequent plan reports no changes. Preserve the previously
managed `/var/lib/lab-inventory/previous.json` and its resource in state. Keep the
supplied manifests unchanged, and leave the project usable without command-line
variable overrides.

Check: `make lab-check NAME=terraform-address-and-output-drift` (from the repo root, on your host).
