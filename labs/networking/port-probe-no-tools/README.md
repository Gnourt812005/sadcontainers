# port-probe-no-tools: check ports without the network tools

**Level:** Easy · **Time:** 15m · **Tags:** linux-bash, bash

The network tools were removed from this host, and nobody can install them today.
Someone still needs to know which of a handful of local ports really have a service behind them.

**Task:** read the ports in `/home/learner/ports.txt` and check each one on `127.0.0.1`.
Write `/home/learner/port-report.txt` with **one line per port**, `PORT open` or `PORT closed`,
sorted by port number, and nothing else. The file already holds an old report with guesses: replace it.

A port is **open** when a service is really answering there: the connection succeeds and the
service sends back data within 2 seconds. A connection that is accepted and then dropped with
nothing sent counts as **closed**. A port nobody listens on is **closed**.

Check: `make lab-check NAME=port-probe-no-tools` (from the repo root, on your host).
