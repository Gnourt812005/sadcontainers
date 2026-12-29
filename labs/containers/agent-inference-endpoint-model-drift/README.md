# agent-inference-endpoint-model-drift: the analyst never publishes

**Level:** Hard · **Time:** 40m · **Tags:** ai, docker, python, podman

A containerized log analyst is supposed to read each batch of service logs dropped into `/in/batch.log` and publish an incident digest at `/out/incident-digest.json`. It keeps retrying and the digest never appears. Its inference backend is a separate service in the same stack, also reachable from the host at `127.0.0.1:8771`.

**Task:** Make the analyst publish a digest for a fresh log batch within fifteen seconds, and keep doing so after the stack is torn down and recreated. Do not modify the analyst's or the backend's source code. Your shell is on the host in the lab's working copy; recreate containers as needed.

Check: `make lab-check NAME=agent-inference-endpoint-model-drift` (from the repo root, on your host). It recreates the stack, so allow about a minute.
