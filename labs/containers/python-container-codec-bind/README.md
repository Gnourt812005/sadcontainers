# python-container-codec-bind: a message service offline

**Level:** Medium · **Time:** 25m · **Tags:** languages, docker, python, podman

A message service fails during startup. A companion client needs to retrieve its message, but cannot reach the service.

**Task:** Restore the service so the companion client can retrieve the message specified in `/srv/manifest.txt` through the service name `app` on port 8731, at `/message`. Keep the application and message catalog unchanged. Your shell is on the host in the lab's working copy; recreate containers as needed.

Check: `make lab-check NAME=python-container-codec-bind` (from the repo root, on your host).
