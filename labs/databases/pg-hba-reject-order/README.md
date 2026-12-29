# pg-hba-reject-order: the app's database login is refused

**Level:** Easy · **Time:** 15m · **Tags:** databases, postgres, linux-bash

The orders app runs on this host and connects to PostgreSQL over TCP at `127.0.0.1`
with the password in `~/orders/database.env`. The app logs say the login is refused,
even though nothing changed in the app and the password is right.

**Task:** make the app's login work over TCP to `127.0.0.1` with the password from
`database.env`, and keep it working after the database restarts.
Do **not** change the app's config file, the role's password, or the database name.

Check: `make lab-check NAME=pg-hba-reject-order` (from the repo root, on your host).
