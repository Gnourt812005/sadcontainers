# internal-api-publicly-reachable: payroll access boundaries

**Level:** Medium · **Time:** 30m · **Tags:** networking, security, linux-bash, podman

A security scan from the guest workstation received answers from the payroll
service, which should be restricted to the operations workstation and health
monitor.

**Task:** Keep all four services running. The guest must not connect to the API
port (8080) or admin port (8081). Ops must reach both, and the monitor must
reach only the health port (8082), not the API or admin ports. The API must
still receive replies to its own outgoing requests. Preserve the application
and make the access boundaries survive recreating the stack.

Your shell is on the host in a working copy of the stack; the Compose project
is `lab-internal-api-publicly-reachable`.

Check: `make lab-check NAME=internal-api-publicly-reachable` (from the repo root, on your host).
