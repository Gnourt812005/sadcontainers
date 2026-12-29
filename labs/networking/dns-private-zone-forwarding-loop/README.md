# dns-private-zone-forwarding-loop: private endpoint discovery stalls

**Level:** Hard · **Time:** 35m · **Tags:** dns, linux-bash

The local endpoint-discovery probe `/usr/local/bin/cedar-probe` cannot resolve
`gateway.cedar.test`, although the HTTP listener is running. The incident began
after a private service migration.

**Task:** restore endpoint discovery and the expected HTTP response. The service
contract is in `/srv/cedar/contract.env`; operational files are under `/etc/cedar/`.
Both DNS services must remain functional after restarting. Keep name resolution
through the local caching service at `127.0.0.1:11553`, and leave `/etc/hosts`
without private-zone overrides. Everything needed is local to this container.

Check: `make lab-check NAME=dns-private-zone-forwarding-loop` (from the repo root, on your host).
