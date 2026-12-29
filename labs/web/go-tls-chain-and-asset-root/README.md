# go-tls-chain-and-asset-root: documents unavailable

**Level:** Medium · **Time:** 25m · **Tags:** languages, linux-bash, web-servers, golang, ssl, systemd

The document service is running, but clients cannot retrieve its pages over verified HTTPS. A separate test of the static pages also fails.

**Task:** restore the page and stylesheet on `docs.lab:9743`. The release manifest is at `/srv/docs/release/manifest.sha256` and the client CA is `/etc/docs/root-ca.pem`. Keep hostname verification enabled and make the service work after a restart.

Check: `make lab-check NAME=go-tls-chain-and-asset-root` (from the repo root, on your host).
