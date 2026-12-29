# vault-pki-renewal-domain-denied: documentation HTTPS unavailable

**Level:** Medium · **Time:** 30m · **Tags:** applications, hashicorp-vault, nginx, ssl, web-servers

The documentation site at `https://docs.lab.test:9463/` fails certificate
validation, and its maintenance team's certificate renewal request is rejected.
Service inventory and maintenance credentials are in `/etc/docs/`.

**Task:** restore verified HTTPS for the documentation page, including after
the web service restarts. Keep the existing certificate authority and issuance
role, and keep issuance restricted to the documentation hostname. The trusted
CA certificate is `/etc/docs/ca.pem`; all services are local to this machine.

Check: `make lab-check NAME=vault-pki-renewal-domain-denied` (from the repo root, on your host).
