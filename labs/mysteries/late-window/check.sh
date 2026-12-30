#!/usr/bin/env bash
# SPOILER: independently reconciles sealed evidence, then traces the card holder.
set -euo pipefail
export LC_ALL=C
c=/home/learner/cases/late-window
p=/var/lib/quay-archive/evidence
manifest=/var/lib/sadcontainers/late-window/manifest
v=/home/learner/verdict.txt
records() { echo 'Case records altered or missing; reset the lab.'; exit 1; }
unsupported() { echo 'The verdict is not supported by the case record.'; exit 1; }
format() { echo 'Wrong verdict format. Expected keys: culprit, refund, audit_event (once each, as key: value).'; exit 1; }
[[ -f $manifest ]] || records
sha256sum -c --status "$manifest" 2>/dev/null || records
[[ -e $v ]] || { echo 'Verdict file missing: write /home/learner/verdict.txt.'; exit 1; }
[[ -f $v && ! -L $v && $(stat -c %s "$v") -le 1024 ]] || format

# Whitespace is a convenience, not another part of the puzzle.
submitted=$(awk '
    {gsub(/\r/,""); sub(/^[[:space:]]+/,""); sub(/[[:space:]]+$/,"")}
    /^$/ {next}
    {
        colon=index($0,":")
        if(!colon) {bad=1; next}
        key=substr($0,1,colon-1); value=substr($0,colon+1)
        sub(/[[:space:]]+$/,"",key); sub(/^[[:space:]]+/,"",value); sub(/[[:space:]]+$/,"",value)
        if(key!="culprit" && key!="refund" && key!="audit_event") bad=1
        if(seen[key]++ || value=="") bad=1
        val[key]=value; n++
    }
    END {
        if(bad || n!=3) print "!"
        else print val["culprit"] "\n" val["refund"] "\n" val["audit_event"]
    }' "$v")
[[ $submitted != '!' ]] || format

# Relay paths come only from the sealed inventory. A learner's extra export,
# even with an identical basename, must never become evidence for the checker.
relay_files=()
while read -r digest path; do
    case $path in "$c"/relay/*) relay_files+=("$path");; esac
done < "$manifest"
((${#relay_files[@]}>0)) || records
receipt=$(sed -n 's/^Receipt: //p' "$c/cash-close.txt")
expected=$(awk -F '\t' -v receipt="$receipt" -v p="$p" -v c="$c" '
    FILENAME==p "/bulletins.tsv" {
        if($1==receipt) {bulletins++; b=$2; day=$3; lo=$4; hi=$5} next
    }
    FILENAME==c "/reconciliation/returns.tsv" {
        if($1==b && $3<=hi && $4=="ACCEPTED") covered[$1 SUBSEP $2]=1
        next
    }
    FILENAME==c "/reconciliation/waivers.tsv" {
        if($1==b && $3==day && $4=="ACTIVE") covered[$1 SUBSEP $2]=1
        next
    }
    FILENAME==p "/refunds.tsv" {
        if($2==b && $4>=lo && $4<=hi && $5=="CIVIC" && $6=="PAID" && !covered[$2 SUBSEP $3]) {
            payments++; refund=$1; deposit=$3; amount=$7
        }
        next
    }
    FILENAME==p "/refund-details.tsv" {
        if($1==b && $2==refund) {details++; base=$3; event=$4; from=$5; through=$6} next
    }
    FILENAME==p "/sessions.tsv" {
        k=$1 SUBSEP $2; scount[k]++; card[k]=$3; opened[k]=$4; closed[k]=$5; confirmed[k]=$6
        next
    }
    FILENAME==p "/assignments.tsv" {
        n++; abatch[n]=$1; acard[n]=$3; aname[n]=$5; issued[n]=$6; revoked[n]=$7
        next
    }
    {
        parts=split(FILENAME,path,"/")
        if(path[parts]!=base) next
        text=$0; gsub(/\r/,"",text); split(text,f,"|")
        for(j=1;j<=6;j++) {sub(/^[ \t]+/,"",f[j]); sub(/[ \t]+$/,"",f[j]); f[j]=toupper(f[j])}
        if(f[1]>=from && f[1]<=through && f[2]==event && f[3]=="RELEASE[PROD]" && f[4]=="COMMIT" && f[6]==b) {
            commits++; at=f[1]; session=f[5]
        }
    }
    END {
        k=b SUBSEP session
        if(bulletins!=1 || payments!=1 || details!=1 || commits!=1 || scount[k]!=1 || confirmed[k]!="CONFIRMED" || opened[k]>at || (closed[k]!="-" && at>=closed[k])) {print "!"; exit}
        badge=card[k]
        for(i=1;i<=n;i++) if(abatch[i]==b && acard[i]==badge && issued[i]<=at && (revoked[i]=="-" || at<revoked[i])) {holders++; name=aname[i]}
        if(holders!=1) {print "!"; exit}
        print name "\t" refund "\t" event "\t" amount "\t" b "\t" at "\t" session "\t" badge "\t" deposit
    }' "$p/bulletins.tsv" "$c/reconciliation/returns.tsv" "$c/reconciliation/waivers.tsv" \
    "$p/refunds.tsv" "$p/refund-details.tsv" "$p/sessions.tsv" "$p/assignments.tsv" "${relay_files[@]}") || records
[[ $expected != '!' && -n $expected ]] || records
IFS=$'\t' read -r name refund event amount batch at session badge deposit <<< "$expected"
[[ $submitted == "$name"$'\n'"$refund"$'\n'"$event" ]] || unsupported

printf '%s\n' \
    "$name released $refund for $amount minor units." \
    "Event $event tied the payment to card $badge at $at." \
    "Deposit $deposit had neither a timely return nor an active waiver." \
    'Sen sent the windbreak money back to the windbreak fund.' \
    'Accounts called this a recovery. The windbreaks declined to comment.' \
    'Next year the money gets a rope through it too.'
