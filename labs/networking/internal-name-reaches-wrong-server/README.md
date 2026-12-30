# internal-name-reaches-wrong-server: yesterday's prices

**Level:** Easy · **Time:** 15m · **Tags:** linux-bash, dns, web-servers

On this machine, `http://catalog.cedar.test/prices.txt` returns the 2026
price list instead of the 2027 list. The DNS team reports that its record is correct.

**Task:** make the catalog name resolve through DNS to the current server at
`127.0.0.23`, and make the URL return the 2027 list. The name must follow DNS;
leave no local address override for it. Keep local-file name resolution working.

`printer.cedar.test` must still resolve to `127.0.0.22`, and its
`http://printer.cedar.test/prices.txt` URL must still return the 2026 list.
Keep both web servers available on their original addresses and port 80, with
both price lists unchanged. Preserve the DNS zone data in `/etc/cedar-dns.hosts`;
the resolver at `127.0.0.1` must keep serving the original catalog record.

Check: `make lab-check NAME=internal-name-reaches-wrong-server` (from the repo root, on your host).
