# image-layout-mount-shadow: missing portal assets

**Level:** Medium · **Time:** 25m · **Tags:** docker, podman, nginx, web-servers

The portal behind the gateway on port 8793 is missing its page and stylesheet. Several release images are available locally, and `release-manifest.sha256` identifies the expected files.

**Task:** restore the portal so the page and stylesheet match the release manifest after the stack is recreated. Keep the release assets image-backed and unchanged.

Check: `make lab-check NAME=image-layout-mount-shadow` (from the repo root, on your host).
