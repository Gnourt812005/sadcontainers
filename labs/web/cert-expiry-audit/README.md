# cert-expiry-audit: certificates due for renewal

**Level:** Easy · **Time:** 15m · **Tags:** web-servers, ssl

The certificate inventory in `/srv/certs/inbox/` has grown over the years. The renewal window opens soon, and the on-call wants one list of what must be renewed.

**Task:** write `/home/learner/expiring.txt` with the file names (basenames, one per line) of every certificate that expires within the next 21 days or has already expired. Leave out files that are not certificates. A file that holds several certificates is judged by its first one, the server's own certificate. Do not change or delete anything in `/srv/certs/`.

Check: `make lab-check NAME=cert-expiry-audit` (from the repo root, on your host).
