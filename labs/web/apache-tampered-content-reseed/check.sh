#!/usr/bin/env bash
# SPOILER: verify exact public bytes through real publications and Apache restarts.
set -euo pipefail
fail() { echo "$*"; exit 1; }
trap 'fail "verification could not complete"' ERR
scratch=$(mktemp -d /run/fieldnotes-check.XXXXXX)
trap 'rm -rf -- "$scratch"' EXIT
deadline=$((SECONDS + 8))

# Keep the expected hashes independent of the learner-editable release manifest.
cat > "$scratch/expected" <<'EOF'
12ceeeb0d220882dc9ae547f470bfa76cc3ba82d4c503d313a2d88c27e57fa88 index.html
00fa851687064a2e801242efc917374f13863aae4077b05bb55457ff389b1460 guide.html
7826deea2f2c05c87604e3940fd2416dabf8aaf30c61a758679d987aee0e0b23 assets/site.css
00ea786adc8c48848d45ecbe8e5af70441ba2cff74610f2c20479064eaac1e52 assets/mark.svg
EOF

fetch() {
    local code
    code=$(curl --noproxy '*' --silent --max-time 0.4 \
        --output "$scratch/body" --write-out '%{http_code}' \
        "http://127.0.0.1:9173/$1") || fail "HTTP request failed for /$1"
    [[ $code == "$2" ]] || fail "HTTP /$1 returned $code; expected $2"
}

verify_site() {
    local expected path actual pid
    systemctl is-active --quiet apache2.service || fail "Apache is not running"
    pid=$(systemctl show apache2.service -p MainPID --value)
    [[ $(readlink "/proc/$pid/exe") == /usr/sbin/apache2 ]] || fail "Apache is not the running server"
    ss -H -ltnp 'sport = :9173' | grep '"apache2"' >/dev/null || fail "Apache is not listening on port 9173"
    while read -r expected path; do
        [[ -f /srv/fieldnotes/public/$path ]] || fail "deployed file $path is missing"
        actual=$(sha256sum "/srv/fieldnotes/public/$path")
        [[ ${actual%% *} == "$expected" ]] || fail "deployed file $path differs from the release"
        fetch "$path" 200
        actual=$(sha256sum "$scratch/body")
        [[ ${actual%% *} == "$expected" ]] || fail "HTTP bytes differ for /$path"
    done < "$scratch/expected"
    fetch '' 200
    actual=$(sha256sum "$scratch/body")
    [[ ${actual%% *} == 12ceeeb0d220882dc9ae547f470bfa76cc3ba82d4c503d313a2d88c27e57fa88 ]] \
        || fail "the landing page differs from the release"
    [[ -f /srv/fieldnotes/public/private/credentials.txt ]] || fail "the private fixture was deleted"
    printf '%s\n' 'fieldnotes-demo-token=offline-fixture-only' > "$scratch/private"
    cmp -s "$scratch/private" /srv/fieldnotes/public/private/credentials.txt \
        || fail "the private fixture was changed"
    for path in private/ private/credentials.txt .htaccess private/.htaccess; do
        local code
        code=$(curl --noproxy '*' --silent --max-time 0.4 \
            --output "$scratch/body" --write-out '%{http_code}' \
            "http://127.0.0.1:9173/$path") || fail "private-file request failed"
        [[ $code == 403 || $code == 404 ]] || fail "HTTP /$path is not protected"
    done
}

publication_start() {
    systemctl show fieldnotes-publish.service -p ExecMainStartTimestampMonotonic --value
}

restart_apache() {
    local previous_pid state pid result status
    previous_pid=$(systemctl show apache2.service -p MainPID --value)
    systemctl restart --no-block apache2.service >/dev/null 2>&1 \
        || fail "Apache restart could not be queued"
    # Queuing a restart is not proof it completed: wait for a new running parent.
    # Use the overall budget rather than a separate, overly short stop timeout.
    while :; do
        (( SECONDS < deadline )) || fail "Apache restart exceeded the verification time budget"
        state=$(systemctl show apache2.service -p ActiveState --value)
        if [[ $state == failed ]]; then
            result=$(systemctl show apache2.service -p Result --value)
            status=$(systemctl show apache2.service -p ExecMainStatus --value)
            fail "Apache failed during restart (result=$result, status=$status)"
        fi
        pid=$(systemctl show apache2.service -p MainPID --value)
        if [[ $state == active && $pid != 0 && $pid != "$previous_pid" ]]; then
            return
        fi
        sleep 0.1
    done
}

systemctl is-active --quiet fieldnotes-publish.timer || fail "recurring publication is not running"
verify_site
previous=$(publication_start)
for interval in 1 2 3; do
    # Observe actual scheduled service executions, rather than just sleeping and
    # allowing a stopped publisher to masquerade as a durable repair.
    while :; do
        (( SECONDS < deadline )) || fail "three successful publication intervals were not observed in time"
        systemctl is-active --quiet fieldnotes-publish.timer || fail "recurring publication stopped"
        current=$(publication_start)
        state=$(systemctl show fieldnotes-publish.service -p ActiveState --value)
        if [[ -n $current && $current != 0 && $current != "$previous" && $state == inactive ]]; then
            [[ $(systemctl show fieldnotes-publish.service -p Result --value) == success ]] \
                || fail "publication failed"
            [[ $(systemctl show fieldnotes-publish.service -p ExecMainStatus --value) == 0 ]] \
                || fail "publication exited unsuccessfully"
            previous=$current
            break
        fi
        sleep 0.1
    done
    verify_site
    restart_apache
    verify_site
done
echo "approved content survived three publications and Apache restarts; private files are protected"
