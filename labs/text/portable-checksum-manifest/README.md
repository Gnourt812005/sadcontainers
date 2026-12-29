# portable-checksum-manifest: a consistent file manifest

**Level:** Medium · **Time:** 25m · **Tags:** linux-bash, bash, data-processing

The manifest generator at `/srv/manifest/manifest.sh` produces inconsistent results when run with different shells.

**Task:** repair the generator. From `/srv/manifest/files`, run it with the path to a file list as its single argument, for example `dash /srv/manifest/manifest.sh /srv/manifest/files.list`. It must print one `relative-path|bytes|sha256` record per listed file, sorted by relative path in the C locale. Its output must be identical under `dash`, `bash`, and `zsh`, and reflect the current contents of the files. The list contains one relative path per line; paths contain neither pipes nor embedded newlines.

Check: `make lab-check NAME=portable-checksum-manifest` (from the repo root, on your host).
