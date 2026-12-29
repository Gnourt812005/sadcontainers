# nginx-key-archive-mismatch: documentation HTTPS is unavailable

**Level:** Medium · **Time:** 25m · **Tags:** nginx, ssl, web-servers

The local documentation site cannot start HTTPS after certificate maintenance. Its address is `https://docs.lab.test:9453/`. The site's PKI files and offline CA are under `/srv/docs-pki/`.

**Task:** restore the documentation page over HTTPS with a currently valid certificate for `docs.lab.test`, trusted by the supplied lab CA and using the site's recorded public key. The service must work after nginx restarts.

Check: `make lab-check NAME=nginx-key-archive-mismatch` (from the repo root, on your host).
