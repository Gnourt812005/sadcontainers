# mongodb-replica-member-address-drift: an unhealthy replica set

**Level:** Medium · **Time:** 35m · **Tags:** databases, mongodb, podman

The `harbor` MongoDB replica set cannot keep all three members healthy or reliably complete majority writes. The stack runs as three containers named `mongo1`, `mongo2`, and `mongo3` in this project's Compose network.

**Task:** restore the replica set so it has one primary and two healthy secondaries, and writes reach all members. Preserve the existing database contents and initialization script. The repair must survive recreating the stack.

Check: `make lab-check NAME=mongodb-replica-member-address-drift` (from the repo root, on your host).
