#!/usr/bin/env bash
# SPOILER: investigates the public records and submits the resulting verdict.
set -euo pipefail
export LC_ALL=C
case_dir=/home/learner/cases/paper-tide
paths=$(cd "$case_dir" && find . -type f | sed 's|^./||')

investigate() {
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
    printf 'culprit: %s\napply_trace: %s\nbadge: %s\n' "$name" "$trace" "$badge"
}

investigate > /home/learner/verdict.txt
chown learner:learner /home/learner/verdict.txt
