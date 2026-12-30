#!/usr/bin/env bash
# SPOILER: verifies the sealed records, then reconstructs the whole chain.
set -euo pipefail
export LC_ALL=C
case_dir=/home/learner/cases/paper-tide
manifest=/var/lib/sadcontainers/paper-tide/manifest
verdict=/home/learner/verdict.txt

if [[ ! -f $manifest ]] || ! (cd "$case_dir" && sha256sum -c --quiet "$manifest") >/dev/null 2>&1; then
    echo 'Case records altered or missing; reset the lab.'
    exit 1
fi
if [[ ! -f $verdict || -L $verdict ]]; then
    echo 'Verdict file missing.'
    exit 1
fi
if [[ $(wc -c < "$verdict") -gt 1024 ]] || ! awk '
    {
        gsub(/\r/, ""); sub(/^[ \t]+/, ""); sub(/[ \t]+$/, "")
        if ($0=="") next
        p=index($0, ":"); if (!p) exit 1
        k=substr($0,1,p-1); v=substr($0,p+1)
        sub(/[ \t]+$/, "", k); gsub(/^[ \t]+|[ \t]+$/, "", v)
        if ((k!="culprit" && k!="apply_trace" && k!="badge") || v=="" || seen[k]++) exit 1
        n++
    }
    END { if (n!=3) exit 1 }
' "$verdict"; then
    echo 'Wrong format: expected keys culprit, apply_trace, badge, each once.'
    exit 1
fi
paths=$(awk '{sub(/^[^ ]+  \.\//, ""); print}' "$manifest")
# Added notebooks and copied exports are not evidence. Restrict both discovery
# and direct reads to paths sealed when the case was created.
for path in incident.txt telemetry/jobs.tsv collector/request-spool.txt access/sessions.tsv registry/issued.tsv registry/revoked.tsv; do
    if ! printf '%s\n' "$paths" | awk -v p="$path" '$0==p {found=1} END {exit !found}'; then
        echo 'Case records altered or missing; reset the lab.'
        exit 1
    fi
done

reconstruct() {
    # The opening note identifies a job, not an operator or a kiosk.
    job=$(sed -n 's/^First bad print: //p' "$case_dir/incident.txt")
    row=$(awk -F '\t' -v j="$job" '$1==j {print}' "$case_dir/telemetry/jobs.tsv")
    [[ -n $row && $(printf '%s\n' "$row" | wc -l) == 1 ]] || return 1
    IFS=$'\t' read -r _ kiosk hi lo revision condition <<< "$row"
    [[ $condition == COUNTER_ZERO ]] || return 1

    audit=$(printf '%s\n' "$paths" | awk -F / -v name="audit-$kiosk.tsv" '
        $1=="exports" && $NF==name {print}
    ')
    [[ -n $audit && $(printf '%s\n' "$audit" | wc -l) == 1 ]] || return 1
    row=$(awk -F '\t' -v k="$kiosk" -v r="$revision" -v lo="$lo" -v hi="$hi" '
        $1>lo && $1<=hi && $2==k && $3==r &&
        $4=="APPLY[prod]" && $5=="COUNTER_ZERO" && $6=="OK" {print}
    ' "$case_dir/$audit")
    [[ -n $row && $(printf '%s\n' "$row" | wc -l) == 1 ]] || return 1
    IFS=$'\t' read -r at _ _ _ setting _ trace order <<< "$row"

    # Repair presentation without erasing token boundaries or retry suffixes.
    mapping=$(tr -d '\r' < "$case_dir/collector/request-spool.txt" |
        tr '[:lower:]' '[:upper:]' |
        sed -E 's/^ +//; s/ +$//; s/ *= */=/g; s/ *\| */|/g' |
        awk -F '|' -v t="$trace" '$1=="TRACE=" t {
            sub(/^SESSION=/,"",$2); sub(/^TERMINAL=/,"",$3)
            print $2 "\t" $3
        }')
    [[ -n $mapping && $(printf '%s\n' "$mapping" | wc -l) == 1 ]] || return 1
    IFS=$'\t' read -r session terminal <<< "$mapping"
    badge=$(awk -F '\t' -v s="$session" -v t="$at" -v term="$terminal" '
        $2==s && $1<=t && $3=="OPEN" && $5=="OK" && $6==term {print $4}
    ' "$case_dir/access/sessions.tsv")
    [[ -n $badge && $(printf '%s\n' "$badge" | wc -l) == 1 ]] || return 1
    closed=$(awk -F '\t' -v s="$session" -v t="$at" '
        $2==s && $1<=t && $3=="CLOSE" {print}
    ' "$case_dir/access/sessions.tsv")
    [[ -z $closed ]] || return 1

    # A confirmed card identifies its holder at the write, not at the snapshot.
    employee=$(awk -F '\t' -v b="$badge" -v t="$at" '
        NR==FNR {if ($2<=t) closed[$1]=1; next}
        $2==b && $4<=t && !closed[$1] {print $3}
    ' "$case_dir/registry/revoked.tsv" "$case_dir/registry/issued.tsv")
    [[ -n $employee && $(printf '%s\n' "$employee" | wc -l) == 1 ]] || return 1
    person="people/$employee.txt"
    orderfile="orders/$order.tsv"
    for path in "$person" "$orderfile"; do
        printf '%s\n' "$paths" | awk -v p="$path" '
            $0==p {n++} END {exit n!=1}
        ' || return 1
    done
    name=$(sed -n 's/^Name=//p' "$case_dir/$person")
    [[ -n $name && $(printf '%s\n' "$name" | wc -l) == 1 ]] || return 1

    # Identity is only half the question: compare every grant in the order.
    authorized=$(awk -F '\t' -v o="$order" -v k="$kiosk" -v s="$setting" -v t="$at" '
        $1==o && $2==k && $3==s && $4=="prod" && $5<=t && $6>=t {print}
    ' "$case_dir/$orderfile")
    [[ -z $authorized && $(awk 'END{print NR}' "$case_dir/$orderfile") == 1 ]] || return 1
    # These order fields also make the closing note specific to this case.
    IFS=$'\t' read -r _ _ allowed environment _ _ < "$case_dir/$orderfile"
    printf '%s\n' "$name" "$trace" "$badge" "$kiosk" "$order" "$allowed" "$environment" "$at"
}

if ! result=$(reconstruct); then
    echo 'The verdict is not supported by the case record.'
    exit 1
fi
mapfile -t expected <<< "$result"
if ! awk -v n="${expected[0]}" -v t="${expected[1]}" -v b="${expected[2]}" '
    {
        gsub(/\r/, ""); sub(/^[ \t]+/, ""); sub(/[ \t]+$/, "")
        if ($0=="") next
        p=index($0, ":"); k=substr($0,1,p-1); v=substr($0,p+1)
        sub(/[ \t]+$/, "", k); gsub(/^[ \t]+|[ \t]+$/, "", v)
        a[k]=v
    }
    END {exit !(a["culprit"]==n && a["apply_trace"]==t && a["badge"]==b)}
' "$verdict"; then
    echo 'The verdict is not supported by the case record.'
    exit 1
fi
printf '%s\n' \
    "Inspector Sen closed the file on ${expected[0]}." \
    "At ${expected[7]}, trace ${expected[1]} sent ${expected[3]} to counter zero." \
    "Card ${expected[2]} confirmed the session; ${expected[4]} covered ${expected[5]} in ${expected[6]}." \
    'The idea was apparently to shorten the queue by removing its destination.' \
    'An efficient plan, if nobody in the queue intended to arrive.' \
    'Accounts has requested a counter zero. Sen has requested a chair.'
