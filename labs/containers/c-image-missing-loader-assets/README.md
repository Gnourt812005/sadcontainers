# c-image-missing-loader-assets: release service will not start

**Level:** Medium · **Time:** 30m · **Tags:** languages, c, docker, podman

The compact image for the release service builds successfully, but its container
will not stay up. The release page should be available on port 8471.

**Task:** repair the image build so a fresh compose build starts `app` and the
`client` service can retrieve this page from `http://app:8471/`:

```text
Harbor release 2026.12
Channel: stable
```

Keep the supplied application and page unchanged. The runtime image must contain
neither a compiler nor a build tree, and must work without mounted files.
The `tools` service supplies local build dependencies and diagnostic utilities.
Work in this directory on your host; all required base images are already local.

Check: `make lab-check NAME=c-image-missing-loader-assets` (from the repo root, on your host).
