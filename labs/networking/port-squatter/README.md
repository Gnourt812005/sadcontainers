# port-squatter: the port is already taken

**Level:** Easy · **Time:** 20m · **Tags:** linux-bash, web-servers, systemd

The `ledger-api` service fails at start-up. Its journal says it could not get the port it needs.
Something else on this host already holds that port, and nobody remembers why.

**Task:** get `ledger-api` running again, so it prints its OK line and answers HTTP.
The status page on this host must keep answering HTTP too. Do not stop, disable or mask it.

Check: `make lab-check NAME=port-squatter` (from the repo root, on your host).
