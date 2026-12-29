# build-cache-artifact-version-drift: a release that will not advance

**Level:** Medium · **Time:** 30m · **Tags:** docker, podman

The application was rebuilt for release 3.2.1, but requests to
`http://127.0.0.1:8861/` still return an older release. The application and its
companion proxy are running in this Compose project. All application source
dependencies are supplied locally.

**Task:** make the `release-probe:candidate` image's executable and embedded
`/opt/release-probe/release.txt` manifest both report 3.2.1, and serve that release
through the proxy on port 8861. Keep the local source inputs and both services.
Subsequent builds, including builds after a release manifest change, must produce
matching executable and manifest versions without manual cleanup.

Check: `make lab-check NAME=build-cache-artifact-version-drift` (from the repo root, on your host).
