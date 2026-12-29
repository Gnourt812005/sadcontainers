# account-import-literal-passwords: staff onboarding

**Level:** Medium · **Time:** 25m · **Tags:** linux-bash, bash

The staff onboarding records in `/srv/onboarding/accounts.tsv` need to be applied. Each tab-separated record contains a username, a supplementary group, and a password. The groups already exist. One account is already in use, and its home files must remain unchanged.

**Task:** create an executable `/usr/local/sbin/import-staff` that accepts the manifest path as its sole argument and reconciles every record. Each account must accept its assigned password and belong to its listed supplementary group. Apply the manifest now; running the same import again must also succeed without changing the existing account's home files. Preserve any other supplementary groups on existing accounts.

Check: `make lab-check NAME=account-import-literal-passwords` (from the repo root, on your host).
