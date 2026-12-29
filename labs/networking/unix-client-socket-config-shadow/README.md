# unix-client-socket-config-shadow: the diagnostic handshake fails

**Level:** Hard · **Time:** 35m · **Tags:** linux-bash, linux-other, systemd

The supplied `/usr/local/bin/relay-diagnostic` executable exits before completing
its local service handshake. Operations uses the `diagnostic` account to run it:

```sh
sudo -u diagnostic /usr/local/bin/relay-diagnostic sample-request
```

**Task:** restore the handshake so this command returns valid JSON with the
requested challenge and the current backend identifier. It must also work with
new challenges after the backend service restarts. Keep the supplied client and
backend executables unchanged. Their interface documentation is installed at
`/usr/local/share/relay/README.md`.

Check: `make lab-check NAME=unix-client-socket-config-shadow` (from the repo root, on your host).
