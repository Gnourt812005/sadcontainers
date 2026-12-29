# cache-unreachable: the cache is up, the app is unhappy

**Level:** Easy · **Time:** 15m · **Tags:** docker, databases, podman, redis

The web app at `http://127.0.0.1:8873/` reports that its cache is unavailable,
although the cache container is running.

**Task:** restore the app so it returns `OK` and reaches Redis using the service
name `cache`. Keep both services running and preserve the fix in the Compose
configuration so it survives recreation.

Your shell runs on the host, in a working copy of this stack. The Compose
project is `lab-cache-unreachable`; both services are defined in `compose.yaml`.

Check: `make lab-check NAME=cache-unreachable` (from the repo root, on your host).
