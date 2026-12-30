#!/usr/bin/env bash
# SPOILER: follows the public reading service and reconciles every page.
set -euo pipefail
export LC_ALL=C
c=/home/learner/cases/late-window
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# The opening note supplies the entry; no private archive path is needed.
url=$(sed -n 's/^Entry: //p' "$c/cash-close.txt")
base=${url%%\?*}
curl -fsS -D "$work/bulletin.headers" -o "$work/bulletin" "$url"
desk=$(tr -d '\r' < "$work/bulletin.headers" | sed -n 's/^X-Archive-Desk: //p')
batch=$(sed -n 's/^batch=//p' "$work/bulletin")
day=$(sed -n 's/^day=//p' "$work/bulletin")
start=$(sed -n 's/^start=//p' "$work/bulletin")
end=$(sed -n 's/^end=//p' "$work/bulletin")
curl -fsS -L -c "$work/cookies" -b "$work/cookies" \
    -H "X-Archive-Desk: $desk" --data-urlencode "batch=$batch" \
    --data-urlencode purpose=return-review "$base?op=slip" > "$work/reading"
opts=(-fsS -b "$work/cookies" -H "X-Archive-Desk: $desk")
next=$(sed -n 's/^rows_url=//p' "$work/reading")
[[ -n $next ]]
: > "$work/rows"
while [[ -n $next ]]; do
    curl "${opts[@]}" -D "$work/page.headers" -o "$work/page" "$next"
    cat "$work/page" >> "$work/rows"
    next=$(tr -d '\r' < "$work/page.headers" | sed -n 's/^Link: <\(.*\)>; rel="next"$/\1/p')
done

# Join on the composite key. A matching deposit in a different batch cannot
# cover this payment; returns before the window still count.
awk -F '\t' -v b="$batch" -v lo="$start" -v hi="$end" '
    $2==b && $4>=lo && $4<=hi && $5=="CIVIC" && $6=="PAID" {print $2 "|" $3 "\t" $1}
' "$work/rows" | sort -t $'\t' -k1,1 > "$work/paid"
{
    awk -F '\t' -v b="$batch" -v hi="$end" '$1==b && $3<=hi && $4=="ACCEPTED" {print $1 "|" $2}' "$c/reconciliation/returns.tsv"
    awk -F '\t' -v b="$batch" -v day="$day" '$1==b && $3==day && $4=="ACTIVE" {print $1 "|" $2}' "$c/reconciliation/waivers.tsv"
} | sort -u > "$work/covered"
join -t $'\t' -v 1 "$work/paid" "$work/covered" > "$work/uncovered"
[[ $(wc -l < "$work/uncovered") -eq 1 ]]
refund=$(cut -f2 "$work/uncovered")
curl "${opts[@]}" "$base?op=refund&batch=$batch&id=$refund" > "$work/detail"
basename=$(sed -n 's/^relay=//p' "$work/detail")
event=$(sed -n 's/^event=//p' "$work/detail")
from=$(sed -n 's/^audit_from=//p' "$work/detail")
through=$(sed -n 's/^audit_through=//p' "$work/detail")
mapfile -t files < <(find "$c/relay" -type f -name "$basename")
[[ ${#files[@]} -eq 1 ]]
# Compare a literal operation: brackets in RELEASE[prod] are not a regex class.
awk -F '|' -v e="$event" -v b="$batch" -v lo="$from" -v hi="$through" '
    {
        gsub(/\r/,"")
        for(i=1;i<=6;i++) {sub(/^[ \t]+/,"",$i); sub(/[ \t]+$/,"",$i); $i=toupper($i)}
        if($1>=lo && $1<=hi && $2==e && $3=="RELEASE[PROD]" && $4=="COMMIT" && $6==b) print $1 "\t" $5
    }' "${files[0]}" > "$work/commit"
[[ $(wc -l < "$work/commit") -eq 1 ]]
IFS=$'\t' read -r at session < "$work/commit"
curl "${opts[@]}" "$base?op=session&batch=$batch&id=$session" > "$work/session"
badge=$(sed -n 's/^badge=//p' "$work/session")
opened=$(sed -n 's/^opened_at=//p' "$work/session")
closed=$(sed -n 's/^closed_at=//p' "$work/session")
confirmation=$(sed -n 's/^confirmation=//p' "$work/session")
[[ $confirmation == CONFIRMED && ! $opened > $at && ($closed == - || $at < $closed) ]]
curl "${opts[@]}" "$base?op=allocations&batch=$batch&badge=$badge" > "$work/allocations"
name=$(awk -F '\t' -v t="$at" '$5<=t && ($6=="-" || t<$6) {print $4}' "$work/allocations")
[[ -n $name && $name != *$'\n'* ]]
printf 'culprit: %s\nrefund: %s\naudit_event: %s\n' "$name" "$refund" "$event" |
    runuser -u learner -- tee /home/learner/verdict.txt >/dev/null
chown learner:learner /home/learner/verdict.txt
