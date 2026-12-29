# registry-push-trust-auth-storage: the release image never reaches the registry

**Level:** Hard · **Time:** 40m · **Tags:** applications, docker, podman, ssl

The dispatch team keeps a private registry in this stack, `registry.lab.test:9549`,
next to a `client` container that publishes images and an `app` container that
deploys whatever `dispatch-api:release` the registry holds (it answers on port 9183).

Publishing the locally built `dispatch-api` image fails, so nothing can be deployed.
From the work copy, `./publish.sh` builds the image and pushes it through the client.
Do not change `dispatch-api/Containerfile`.

**Task:** make `registry.lab.test:9549/dispatch-api:release` pushable and freshly
pullable, and make the `app` container serve that release on `http://127.0.0.1:9183/`
after the stack is recreated. TLS verification and authentication must stay enabled.

Your shell runs on the host, in a working copy of this stack. The Compose
project is `lab-registry-push-trust-auth-storage`.

Check: `make lab-check NAME=registry-push-trust-auth-storage` (from the repo root, on your host).
