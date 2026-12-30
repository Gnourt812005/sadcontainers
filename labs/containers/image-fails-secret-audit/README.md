# image-fails-secret-audit: release audit rejected

**Level:** Medium · **Time:** 30m · **Tags:** docker, podman, security

The release image fails its audit because it contains the package-mirror token. The team has removed the token file from the running container, but the release is still rejected.

**Task:** Make a fresh `./build.sh` produce `localhost/lab-image-fails-secret-audit-app:release` without the token or its base64 encoding anywhere in the image, including its layers, history, environment and labels. The original non-empty token in `secrets/` must remain unchanged. The build must authenticate with that token to obtain the valid package bundle, and must fail with an invalid token. Keep the bundle in the image and run the service from the fresh release image at `http://127.0.0.1:8944/`, serving the bundle's payload.

Your shell is on the host in a working copy of the stack. The Compose project is `lab-image-fails-secret-audit`.

Check: `make lab-check NAME=image-fails-secret-audit` (from the repo root, on your host).
