#!/usr/bin/env bash
# SPOILER: sets up the fault. Runs as root inside the lab via stdin.
set -euo pipefail

# Remove the network tools a learner would reach for. Bash can still open TCP
# connections itself (/dev/tcp), and timeout/read are plain shell and coreutils,
# so the task stays doable without them. -f: a missing file is not an error here.
rm -f /usr/bin/ss /usr/bin/curl /usr/bin/lsof

# Services on localhost. "greet" services send a banner on connect; "silent" ones
# accept the connection and hang up without a word: the port listens, nothing answers.
install -d -m 755 /opt/svc
cat > /opt/svc/gateway.py <<'P'
#!/usr/bin/env python3
# Tiny line-based service on 127.0.0.1: greets each client, then hangs up.
# Usage: gateway.py PORT MODE NAME   (MODE: greet | silent)
import socket, sys

port, mode, name = int(sys.argv[1]), sys.argv[2], sys.argv[3]
srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
srv.bind(("127.0.0.1", port))
srv.listen(16)
while True:
    conn, _ = srv.accept()
    if mode == "greet":
        conn.sendall(f"{name} ready\n".encode())
    conn.close()
P
chmod 755 /opt/svc/gateway.py

# Detach from this exec session so the services keep running after break.sh returns.
while read -r port mode name; do
  setsid -f python3 /opt/svc/gateway.py "$port" "$mode" "$name" </dev/null >/dev/null 2>&1
done <<'L'
2222 greet edge-gw
3000 greet dev-web
5050 silent legacy-sync
8081 greet metrics
L
sleep 1

# The port list, unsorted, as an admin would have typed it.
printf '%s\n' 6379 3000 5050 8081 4040 2222 > /home/learner/ports.txt
# An old report with guesses: wrong for several ports, and not sorted.
cat > /home/learner/port-report.txt <<'R'
6379 open
3000 closed
2222 closed
4040 open
5050 open
8081 closed
R
chown learner:learner /home/learner/ports.txt /home/learner/port-report.txt
