# private-subnets-cannot-communicate: the workshop and archive

**Level:** Medium · **Time:** 30m · **Tags:** networking, linux-bash, podman

The workshop and archive services are running, and each host can reach its nearby gateway, but requests between the two networks do not complete.

**Task:** Restore communication in both directions. The workshop must receive a random token from the archive service, and the archive must reach the workshop service. Each service must see the requesting host's original address. Keep each host on its own network and the gateway on both networks, with their existing addresses; preserve the fix when the stack is recreated.

Your shell is on the host in a working copy of the stack. The Compose project is `lab-private-subnets-cannot-communicate`.

Check: `make lab-check NAME=private-subnets-cannot-communicate` (from the repo root, on your host).
