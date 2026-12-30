#!/usr/bin/env bash
# SPOILER: require live metrics, an SSH listener, narrow authorization, and persistence.
set -euo pipefail
rc=0
timeout 9s python3 - <<'PY' || rc=$?
import http.client
import ipaddress
import os
from pathlib import Path
import pwd
import socket
import subprocess
import time


def run(*args):
    return subprocess.check_output(args, text=True, stderr=subprocess.DEVNULL, timeout=2)


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def policy():
    output = run('/usr/sbin/sshd', '-T', '-C',
                 'user=relay,host=localhost,addr=127.0.0.1,laddr=127.0.0.1,lport=22')
    config = dict(line.split(' ', 1) for line in output.splitlines())
    targets = config['permitopen'].split()
    require(len(targets) == 1 and ':' in targets[0],
            'The relay account must permit exactly one metrics destination.')
    host, port = targets[0].rsplit(':', 1)
    addresses = socket.getaddrinfo(host.strip('[]'), int(port), type=socket.SOCK_STREAM)
    require(port == '9317' and addresses and
            all(ipaddress.ip_address(item[4][0]).is_loopback for item in addresses),
            'The relay account must permit only the loopback metrics destination.')
    require(config['allowtcpforwarding'] == 'local' or
            (config['allowtcpforwarding'] in ('yes', 'all') and config['permitlisten'] == 'none'),
            'The relay account must allow local forwarding only.')
    require(config['authenticationmethods'] == 'publickey' or
            (config['passwordauthentication'] == 'no' and
             config['kbdinteractiveauthentication'] == 'no' and
             config['gssapiauthentication'] == 'no' and
             config['hostbasedauthentication'] == 'no' and
             config['pubkeyauthentication'] == 'yes'),
            'The relay account must use key-only authentication.')


def fetch(port):
    connection = http.client.HTTPConnection('127.0.0.1', port, timeout=0.3)
    try:
        connection.request('GET', '/metrics')
        response = connection.getresponse()
        require(response.status == 200, 'The metrics URL must return HTTP 200.')
        return response.read(4096)
    finally:
        connection.close()


def live():
    for unit in ('ssh', 'metrics-endpoint', 'metrics-tunnel'):
        require(run('systemctl', 'is-active', unit + '.service').strip() == 'active',
                'All three services must remain active.')
    sessions = run('ps', '-u', 'relay', '-o', 'comm=').split()
    require(any(name in ('sshd', 'sshd-session') for name in sessions),
            'The relay account must have an active SSH session.')
    expected = Path('/run/cedar-metrics/value').read_bytes()
    require(expected.startswith(b'cedar_samples ') and expected.split()[1].isdigit(),
            'The metrics endpoint must retain its random-value behavior.')
    require(fetch(9317) == expected == fetch(8826),
            'The tunnel must return the current metrics value.')
    endpoint_pid = run('systemctl', 'show', '-p', 'MainPID', '--value',
                       'metrics-endpoint.service').strip()
    # Rootless root lacks SYS_PTRACE: each user can only see its own sockets' owners.
    listeners = run('ss', '-H', '-ltnp').splitlines()
    owned = run('runuser', '-u', 'learner', '--', 'ss', '-H', '-ltnp', 'sport = :8826').splitlines()
    endpoint = []
    for line in listeners:
        address = line.split()[3]
        host, port = address.rsplit(':', 1)
        if port == '9317' or f'pid={endpoint_pid},' in line:
            require(ipaddress.ip_address(host.strip('[]')).is_loopback,
                    'The metrics endpoint must listen on loopback only.')
        if port == '9317':
            endpoint.append(line)
    tunnel = owned
    require(endpoint and tunnel, 'Both metrics listeners must exist.')
    # Socket ownership rejects a relay even if it copies the current response.
    import re
    for line in tunnel:
        pids = re.findall(r'pid=(\d+),', line)
        require(pids, 'The tunnel listener must belong to SSH as learner.')
        for pid in pids:
            exe = run('runuser', '-u', 'learner', '--', 'readlink', f'/proc/{pid}/exe').strip()
            require(exe == '/usr/bin/ssh' and
                    os.stat(f'/proc/{pid}').st_uid == pwd.getpwnam('learner').pw_uid,
                    'The tunnel listener must belong to SSH as learner.')


def ready():
    deadline = time.monotonic() + 2.5
    while True:
        try:
            live()
            return
        except (OSError, ValueError, subprocess.SubprocessError, http.client.HTTPException) as error:
            if time.monotonic() >= deadline:
                raise ValueError('The services must deliver live metrics through SSH on port 8826.') from error
            time.sleep(0.15)


try:
    policy()
    ready()
    # New endpoint values also reject a stale response after service restarts.
    run('systemctl', 'restart', 'ssh.service', 'metrics-endpoint.service', 'metrics-tunnel.service')
    policy()
    ready()
except (OSError, ValueError, KeyError, subprocess.SubprocessError, http.client.HTTPException) as error:
    print(str(error) if isinstance(error, ValueError) else 'The metrics services or their configuration are unavailable.')
    raise SystemExit(1)
print('Live metrics are available through the restricted SSH tunnel after restarts.')
PY
if [[ $rc == 124 ]]; then
    echo 'The metrics services did not recover within the check deadline.'
    exit 1
fi
exit "$rc"
