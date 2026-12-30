# web-port-unreachable: tracking service out of reach

**Level:** Easy · **Time:** 15m · **Tags:** docker, podman, web-servers

The parcel tracking service is running and healthy, but its documented address,
`http://127.0.0.1:8941/track?id=parcel-42`, does not answer from the host.

**Task:** restore live tracking responses for arbitrary parcel IDs at that
address. Keep the service in its Compose stack, with port 8941 published only
on `127.0.0.1`, and make the repair survive recreation of the stack. Do not use
host networking or a separate container to provide the service.

Your shell runs on the host in a working copy of the stack. The Compose project
is `lab-web-port-unreachable`.

Check: `make lab-check NAME=web-port-unreachable` (from the repo root, on your host).
