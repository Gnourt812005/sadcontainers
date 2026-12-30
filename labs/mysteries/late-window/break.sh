#!/usr/bin/env bash
# SPOILER: constructs one uncovered payment among ordinary archive records.
set -euo pipefail
export LC_ALL=C
c=/home/learner/cases/late-window
p=/var/lib/quay-archive/evidence
www=/srv/quay-archive/www
state=/var/lib/sadcontainers/late-window
seed=${LAB_SEED:-$(od -An -N4 -tu4 /dev/urandom | tr -d ' ')}
[[ $seed =~ ^[0-9]+$ ]] || { echo 'LAB_SEED must be an unsigned integer.'; exit 1; }
mkdir -p "$c"/{reconciliation,relay,interviews,hints} "$p" "$www" "$state" /run/quay-archive/readers
chmod 700 "$state"
mkdir -p "$c"/relay/cabinet-{1,2,3,4,5,6}

# Identifiers are allocated once per domain. Every payment gets the same
# detail, relay and card history, so the interesting one has no special shape.
awk -v seed="$seed" -v c="$c" -v p="$p" '
function id(prefix, width,    n,k) {
    do { n=int((0.1+0.9*rand()) * (10^width)); k=prefix SUBSEP n } while (used[k])
    used[k]=1
    return sprintf("%s-%0*d", prefix, width, n)
}
function emit(file, text, key) {
    if (key == "") key=sprintf("%.12f",rand())
    printf "%s\t%s\n", key, text > file
}
function sample(lo,hi) { return lo+int(rand()*(hi-lo+1)) }
function stamp(seconds,date) {
    if(date=="") date=day
    return sprintf("%sT%02d:%02d:%02dZ",date,int(seconds/3600),int(seconds/60)%60,seconds%60)
}
# Small exports should not acquire repeated clock values just by rounding.
# Allocate their timestamps without replacement, as with their identifiers.
function clock(lo,hi,scope,date,    t,k) {
    if(date=="") date=day
    do { t=sample(lo,hi); k=scope SUBSEP date SUBSEP t } while(clocked[k])
    clocked[k]=1
    return t
}
function returned(b,d,t,state) {
    emit(c "/reconciliation/returns.tsv",b "\t" d "\t" t "\t" state "\t" id("RT",6),t)
}
function relay(file,t,e,op,out,s,b,    text) {
    text=t " | " e " | " op " | " out " | " s " | " b
    if (rand()<0.5) text=tolower(text)
    if (rand()<0.4) gsub(/ \| /,"|",text)
    if (rand()<0.5) text=text "\r"
    # Keep the sort key clean even when the exported line has case damage.
    emit(file,text,toupper(t))
}
BEGIN {
    srand(seed)
    split("Amina Diallo;Linh Pham;Omar Haddad;Sofia Reyes;Dev Patel;Mina Okafor;Bao Tran;Salma Haddad;Luis Costa;Noura Elmi;Iris Novak;Ravi Menon;Aya Sato;Tariq Ali;Noor Hassan;Elena Marin;Mateo Silva;Ada Mensah;An Tran;Zara Khan;Pavel Orlov;Ines Duarte;Yara Salem;Jun Park", pool,";")
    for(i=1;i<=5;i++) {
        do { x=1+int(rand()*24) } while(taken[x]); taken[x]=1; name[i]=pool[x]
        badge[i]=id("B",3); employee[i]=id("E",5)
        do { x=1+int(rand()*5) } while(kindused[x]); kindused[x]=1; kind[i]=x
    }
    daynum=10+int(rand()*18); day=sprintf("2026-09-%02d",daynum)
    previous=sprintf("2026-09-%02d",daynum-1); hour=14+int(rand()*4)
    window_start=hour*3600+10*60; window_end=hour*3600+50*60
    start=stamp(window_start); end=stamp(window_end)
    receipt=id("RC",5); batch=id("BA",5); desk=id("AQ",4); token=id("RD",8)
    for(i=1;i<=6;i++) other[i]=id("BA",5)
    pages=4+int(rand()*3); n=pages*40
    # Rank random sort keys before selecting an interior row. This makes the
    # constraint explicit without placing a special block of rows at the end.
    for(i=1;i<=n;i++) key[i]=rand()
    for(pos=1;pos<=n;pos++) {
        best=0
        for(i=1;i<=n;i++) if(!rank[i] && (!best || key[i]<key[best])) best=i
        rank[best]=pos
    }
    for(a=1;a<=5;a++) {
        do { i=1+int(rand()*n) } while (1+(i-1)%5!=a || (kind[a]==1 && (rank[i]<=40 || rank[i]>n-40 || rank[i]%40==1 || rank[i]%40==0)))
        salient[i]=kind[a]
    }
    printf "Inspector Leila Sen, Quay Works Office\n\n" > c "/cash-close.txt"
    printf "The windbreaks have not all come home. The money is less patient.\n" > c "/cash-close.txt"
    printf "One real refund in this closing window has no return or waiver.\n" > c "/cash-close.txt"
    printf "Find the operator who released it. Keep the records as they are.\n\n" > c "/cash-close.txt"
    printf "Receipt: %s\nDate: %s\nWindow: %s through %s, inclusive.\n",receipt,day,start,end > c "/cash-close.txt"
    printf "Entry: http://127.0.0.1:8787/desk.cgi?op=bulletin&receipt=%s\n\n",receipt > c "/cash-close.txt"
    printf "The reconciliation exports are complete through settlement close.\nAn accepted return may be older than this window. An active waiver covers its whole UTC date.\nDeposit numbers restart in each batch. Do not lend one batch another batch\047s paperwork.\n\n" > c "/cash-close.txt"
    printf "All five desk staff could release refunds. Their duties prove nothing.\nInterviews are in interviews/. Edda Chen keeps the archive.\n\nSubmit /home/learner/verdict.txt with these keys and exact record values:\nculprit: FULL NAME\nrefund: REFUND IDENTIFIER\naudit_event: EVENT IDENTIFIER\n\nOpen an optional hint: base64 -d /home/learner/cases/late-window/hints/01.b64\nHints run from 01 to 04. Scratch notes may stay in this case directory.\n" > c "/cash-close.txt"
    emit(p "/bulletins.tsv",receipt "\t" batch "\t" day "\t" start "\t" end "\t" desk "\t" token)
    for(i=1;i<=6;i++) {
        base[i]="relay-" id("RL",4) ".log"
        file[i]=c "/relay/cabinet-" i "/" base[i]
    }
    for(i=1;i<=pages;i++) cursor[i]=id("CU",8)
    for(i=1;i<=pages;i++) emit(p "/pagination.tsv",batch "\t" cursor[i] "\t" ((i-1)*40+1) "\t" (i*40) "\t" (i<pages ? cursor[i+1] : "-"))
    for(a=1;a<=5;a++) {
        # A recent handover precedes the window on every card. Short gaps
        # between claims avoid both overlaps and artificial shared timestamps.
        handover=clock((hour-2)*3600,(hour-1)*3600+50*60,"allocation")
        card_from[a]=clock(handover+30,handover+180,"allocation")
        card_until[a]=clock((hour+2)*3600,22*3600,"allocation")
        next_issue=clock(card_until[a]+30,card_until[a]+180,"allocation")
        for(j=0;j<3;j++) {
            holder=1+(a+j-1)%5
            issued=(j==0 ? stamp(card_from[a]) : (j==1 ? stamp(clock(8*3600,20*3600,"allocation",previous),previous) : stamp(next_issue)))
            revoked=(j==0 ? stamp(card_until[a]) : (j==1 ? stamp(handover) : "-"))
            emit(p "/assignments.tsv",batch "\t" id("CL",5) "\t" badge[a] "\t" employee[holder] "\t" name[holder] "\t" issued "\t" revoked)
        }
        interview=c sprintf("/interviews/%02d.txt",a)
        printf "Inspector Sen: Your duty?\n%s: %s.\n",name[a],(a==1 ? "Desk training" : a==2 ? "Payment corrections" : a==3 ? "Returns inspection" : a==4 ? "Event exceptions" : "Settlement desk") > interview
        print "Sen: You could release real refunds?" > interview
        print name[a] ": Yes. The same card desk serves all five of us. Each card needs its own code." > interview
        print "Sen: Anything you would rather leave out?" > interview
        if(a==1) {
            print name[a] ": I used the live desk after training. An imaginary balance does not pay for tea." > interview
            print "Sen: What should I read?" > interview
            print name[a] ": The state field. Training looks very grand until it meets Accounts." > interview
        } else if(a==2) {
            print name[a] ": I corrected entries near closing. I prefer a clean sheet to a long discussion." > interview
            print "Sen: What should I read?" > interview
            print name[a] ": The states and times. Void means void. I checked with Accounts twice." > interview
        } else if(a==3) {
            print name[a] ": I signed before the last trolley arrived. The queue was getting personal." > interview
            print "Sen: What should I read?" > interview
            print name[a] ": Returns, including older ones. A windbreak is returned when it is here." > interview
        } else if(a==4) {
            print name[a] ": I let some deposits leave without a return. There is a form for that." > interview
            print "Sen: What should I read?" > interview
            print name[a] ": Waivers, with the date. An exception is not improved by waving at me." > interview
        } else {
            print name[a] ": I wanted the batch shut before supper. I dislike carrying figures home." > interview
            print "Sen: What should I read?" > interview
            print name[a] ": The relay, then card history. The batch closed on time. That is one question." > interview
        }
    }
    for(i=1;i<=n;i++) {
        a=1+(i-1)%5; special=salient[i]
        rf=id("RF",6); dp=id("DP",4); ev=id("EV",6); ss=id("SS",5); alt=id("SS",5)
        session[i]=ss; deposit[i]=dp
        paid_at=clock(window_start+1,window_end-1,"refund")
        fund="CIVIC"; status="PAID"; cover=(rand()<0.7 ? 1 : 2)
        if(!special && i%11==0) { fund="STAFF"; cover=0 }
        if(!special && i%13==0) { status="PAID_TEST"; cover=0 }
        if(!special && i%17==0) { paid_at=clock(hour*3600+51*60,hour*3600+59*60+59,"refund"); cover=0 }
        if(!special && i%19==0) { status="VOID"; cover=0 }
        if(special==1) cover=0
        if(special==2) { status="PAID_TEST"; cover=0 }
        if(special==3) { status="VOID"; cover=0 }
        if(special==4) cover=1
        if(special==5) cover=2
        # One ordinary row at each inclusive edge is enough to exercise it.
        if(!special && cover && !edge_start) {paid_at=window_start; edge_start=1}
        else if(!special && cover && !edge_end) {paid_at=window_end; edge_end=1}
        at=stamp(paid_at)
        emit(p "/refunds.tsv",rf "\t" batch "\t" dp "\t" at "\t" fund "\t" status "\t" (500+100*int(rand()*40)),sprintf("%.12f",key[i]))
        if(cover==1) {
            received=(rand()<0.5 ? stamp(sample(8*3600,20*3600),previous) : stamp(sample(8*3600,paid_at-30)))
            returned(batch,dp,received,"ACCEPTED")
        }
        if(cover==2) emit(c "/reconciliation/waivers.tsv",batch "\t" dp "\t" day "\tACTIVE\t" id("WV",5))
        # A return in another batch is never support for this deposit here.
        returned(other[1],dp,stamp(sample(8*3600,window_end)),"ACCEPTED")
        if(!cover) {
            returned(batch,dp,stamp(sample(8*3600,window_end)),"PENDING")
            returned(batch,dp,stamp(sample(hour*3600+51*60,hour*3600+59*60+59)),"ACCEPTED")
            emit(c "/reconciliation/waivers.tsv",batch "\t" dp "\t" previous "\tACTIVE\t" id("WV",5))
            emit(c "/reconciliation/waivers.tsv",batch "\t" dp "\t" day "\tLAPSED\t" id("WV",5))
        }
        shard=1+int(rand()*6)
        # Previews and retries precede the payment but remain inside its audit
        # interval. A separate release lies outside that interval, not at a
        # fixed clock time shared by every event.
        audit_from=clock(paid_at-50,paid_at-25,"detail")
        audit_until=clock(paid_at+10,paid_at+45,"detail")
        preview_at=paid_at-sample(10,20); retry_at=paid_at-sample(2,8)
        earliest=(card_from[a]+600>paid_at-1800 ? card_from[a]+600 : paid_at-1800)
        outside=sample(earliest,audit_from-1)
        opened=clock(card_from[a]+1,outside-1,"session")
        latest=(paid_at+5400<card_until[a] ? paid_at+5400 : card_until[a]-1)
        closed=clock(paid_at+60,latest,"session")
        attempt=clock(card_from[a]+1,paid_at-60,"session")
        attempt_end=clock(attempt+3,attempt+45,"session")
        session_from[i]=opened; session_until[i]=closed
        lo=stamp(audit_from); hi=stamp(audit_until)
        emit(p "/refund-details.tsv",batch "\t" rf "\t" base[shard] "\t" ev "\t" lo "\t" hi)
        emit(p "/sessions.tsv",batch "\t" ss "\t" badge[a] "\t" stamp(opened) "\t" stamp(closed) "\tCONFIRMED")
        emit(p "/sessions.tsv",batch "\t" alt "\t" badge[1+a%5] "\t" stamp(attempt) "\t" stamp(attempt_end) "\tFAILED")
        relay(file[shard],at,ev,"RELEASE[prod]","COMMIT",ss,batch)
        relay(file[shard],stamp(preview_at),ev,"RELEASE[preview]","COMMIT",alt,batch)
        relay(file[shard],stamp(retry_at),ev,"RELEASE[prod]","RETRY",alt,batch)
        relay(file[shard],stamp(paid_at+sample(1,5)),ev,"RELEASE[prod]","COMMIT",alt,other[2])
        relay(file[shard],stamp(outside),ev,"RELEASE[prod]","COMMIT",ss,batch)
    }
    # Background uses separate batches, while deposit numbers really repeat.
    for(i=1;i<=6500;i++) {
        received=(rand()<0.2 ? stamp(sample(8*3600,20*3600),previous) : stamp(sample(8*3600,window_end)))
        returned(other[sample(1,6)],deposit[sample(1,n)],received,"ACCEPTED")
    }
    for(i=1;i<=900;i++) emit(c "/reconciliation/waivers.tsv",other[1+int(rand()*6)] "\t" deposit[1+int(rand()*n)] "\t" day "\tACTIVE\t" id("WV",5))
    for(i=1;i<=1200;i++) {
        ev=id("EV",6); shard=sample(1,6); owner=sample(1,n); ss=session[owner]
        # Background activity must also fit its confirmed session. Leave room
        # for a preview and retry before the commit, and a separate earlier use.
        paid_at=sample(session_from[owner]+60,session_until[owner]-6); at=stamp(paid_at)
        relay(file[shard],at,ev,"RELEASE[prod]","COMMIT",ss,batch)
        relay(file[shard],stamp(paid_at-sample(10,20)),ev,"RELEASE[preview]","COMMIT",ss,batch)
        relay(file[shard],stamp(paid_at-sample(2,8)),ev,"RELEASE[prod]","RETRY",ss,batch)
        relay(file[shard],stamp(paid_at+sample(1,5)),ev,"RELEASE[prod]","COMMIT",ss,other[2])
        relay(file[shard],stamp(sample(session_from[owner],paid_at-51)),ev,"RELEASE[prod]","COMMIT",ss,batch)
    }
}' < /dev/null

# Logs and returns use clean timestamp keys; other tables keep their export
# order from random keys. Strip all keys before sealing the evidence.
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
while IFS= read -r -d '' f; do
    sort -t $'\t' -k1,1 "$f" | cut -f2- > "$work/ordered"
    cat "$work/ordered" > "$f"
done < <(find "$c/reconciliation" "$c/relay" "$p" -type f -print0)
day=$(sed -n 's/^Date: //p' "$c/cash-close.txt")
mkdir -p "$c/relay/$day"
for i in {1..6}; do mv "$c/relay/cabinet-$i" "$c/relay/$day/"; done

cat > "$c/formats.txt" <<'F'
Quay Works Office export notes

All dates and times are UTC. Times use YYYY-MM-DDTHH:MM:SSZ.
Fields contain no delimiter. Tables have no header row. IDs are case-sensitive,
except relay exports, whose case was damaged in transit. Names are unique.
The evidence date and inclusive settlement window are in cash-close.txt.

Local tab-separated tables:
reconciliation/returns.tsv: batch, deposit, received_at, state, return_receipt
reconciliation/waivers.tsv: batch, deposit, valid_day, state, waiver

Returns and waivers are complete through settlement close. Only ACCEPTED
returns received no later than close count. Older returns count too.
The returns export is in received_at order.
Only ACTIVE waivers for the evidence date count. A deposit belongs to its
batch; matching a deposit number in another batch proves nothing here.

The archive entry is in cash-close.txt. Each response describes the next
request. Keep response headers. Reading slips are for one batch and last
until the lab is reset. Pages and cursors do not change between readings.

Archive rows (tabs): refund_id, batch, deposit, posted_at, fund, state,
amount_minor. Only exact CIVIC and PAID within the inclusive window count.
PAID_TEST is training, VOID does not pay. Amounts are in minor currency units.
Refund detail: relay basename, event ID, inclusive audit_from and audit_through.
The relay tree contains those basenames; discover the file below relay/.

Relay fields (pipes): timestamp, event, operation, outcome, session, batch.
The collector damaged letter case, added spaces around fields, and sometimes
used CRLF line endings. Each relay file is chronological once case is cleaned.
Clean these before comparison. Only the exact
operation RELEASE[prod] and outcome COMMIT record a production payment.
A preview, retry, other batch or time outside the audit interval is not it.

Session response: batch, session, badge, opened_at, closed_at, confirmation.
Only CONFIRMED establishes the assigned card holder. The card requires a
personal code. FAILED is an attempt. The session must be open at the payment:
opened_at <= payment < closed_at; a dash means it has not closed.

Allocation response (tabs): claim, badge, employee, name, issued_at, revoked_at.
History is complete. A dash means no revocation. Assignments cover
[issued_at, revoked_at); use the payment time, not the current host clock.
F
cat > "$c/interviews/06.txt" <<'F'
Inspector Sen: Name and duty?
Edda Chen: Records officer. I keep things that other desks prefer to forget.
Sen: Can a reading slip release a refund?
Edda: Reading slips do not move money. This is the archive's best feature.
Sen: Anything odd about the exports?
Edda: The relay collector eats capitals and leaves crumbs of spaces.
Sen: Is the first page the whole book?
Edda: If it were, I would call it the book. Keep the links and the desk header.
F
printf '%s\n' 'The closing desk is asking about real money in one settlement window.' | base64 > "$c/hints/01.b64"
printf '%s\n' 'An absent return is allowed when the same deposit has an active waiver. Deposit numbers belong to batches.' | base64 > "$c/hints/02.b64"
printf '%s\n' 'The archive gives a desk label, a reading slip and links to later pages. Keep each attached to the next request.' | base64 > "$c/hints/03.b64"
printf '%s\n' 'curl can display response headers, retain cookies and follow a redirect. A later-page link is another request, not part of the current body.' | base64 > "$c/hints/04.b64"

cat > "$www/index.html" <<'F'
<!doctype html><html lang="en"><meta charset="utf-8"><title>Quay archive</title>
<h1>Quay archive</h1><p>Edda Chen, records officer.</p>
<p>Start with the full entry URL on your closing note. It includes your receipt.</p>
F
cat > "$www/desk.cgi" <<'CGI'
#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
p=/var/lib/quay-archive/evidence
readers=/run/quay-archive/readers
base=http://127.0.0.1:8787/desk.cgi
error() {
    printf 'Status: %s\r\nContent-Type: text/plain; charset=utf-8\r\n\r\n%s\n' "$1" "$2"
    exit 0
}
headers() { printf 'Content-Type: text/plain; charset=utf-8\r\n'; }
# Decode only printable ASCII, one character at a time, without shell evaluation.
decode() {
    local rest=${1//+/ } char hex
    decoded=
    while [[ -n $rest ]]; do
        char=${rest:0:1}
        if [[ $char == % ]]; then
            hex=${rest:1:2}
            [[ ${#hex} == 2 && $hex != *[!0-9a-fA-F]* ]] || error '400 Bad Request' 'Wrong percent encoding in a field.'
            [[ $hex != 00 ]] || error '400 Bad Request' 'Wrong field: NUL is not allowed.'
            printf -v char '%b' "\\x$hex"
            rest=${rest:3}
        else
            rest=${rest:1}
        fi
        [[ $char == [[:print:]] ]] || error '400 Bad Request' 'Wrong field: only printable ASCII is allowed.'
        decoded+=$char
    done
}
declare -A form=()
parse() {
    local text=$1 pair key value
    local -a pairs=()
    [[ -n $text ]] || return 0
    IFS='&' read -r -a pairs <<< "$text"
    for pair in "${pairs[@]}"; do
        [[ $pair == *=* ]] || error '400 Bad Request' 'Wrong field: use name=value form fields.'
        decode "${pair%%=*}"; key=$decoded
        case $key in op|receipt|batch|purpose|cursor|id|badge) ;; *) error '400 Bad Request' "Unknown field: $key." ;; esac
        [[ ! -v form[$key] ]] || error '400 Bad Request' "Duplicate field: $key."
        decode "${pair#*=}"; value=$decoded
        form[$key]=$value
    done
}
require() {
    [[ -n ${form[$1]:-} ]] || error '400 Bad Request' "Missing field: $1."
    [[ ${form[$1]} =~ $2 ]] || error '400 Bad Request' "Wrong field: $1."
}
query=${QUERY_STRING:-}
[[ ${#query} -le 2048 ]] || error '400 Bad Request' 'Wrong query: maximum length is 2048 bytes.'
parse "$query"
method=${REQUEST_METHOD:-GET}
# "curl -I" sends HEAD: answer it like GET; the web server drops the body.
[[ $method != HEAD ]] || method=GET
if [[ $method == POST ]]; then
    [[ ${CONTENT_TYPE:-} == application/x-www-form-urlencoded || ${CONTENT_TYPE:-} == 'application/x-www-form-urlencoded;'* ]] || error '400 Bad Request' 'Wrong or missing Content-Type header: use application/x-www-form-urlencoded.'
    length=${CONTENT_LENGTH:-}
    [[ $length =~ ^[0-9]+$ && ${#length} -le 4 ]] || error '400 Bad Request' 'Wrong or missing Content-Length header.'
    length=$((10#$length))
    ((length>0 && length<=4096)) || error '400 Bad Request' 'Wrong Content-Length header: use 1 to 4096 bytes.'
    body=
    IFS= read -r -N "$length" body || error '400 Bad Request' 'Wrong body length: fewer bytes than Content-Length.'
    parse "$body"
elif [[ $method != GET ]]; then
    error '405 Method Not Allowed' 'Wrong method: use GET, or POST for op=slip.'
fi
require op '^(bulletin|slip|reading|rows|refund|session|allocations)$'
op=${form[op]}
for key in "${!form[@]}"; do
    case "$op:$key" in
        *:op|bulletin:receipt|slip:batch|slip:purpose|reading:batch|rows:batch|rows:cursor|refund:batch|refund:id|session:batch|session:id|allocations:batch|allocations:badge) ;;
        *) error '400 Bad Request' "Wrong field for op=$op: $key." ;;
    esac
done
if [[ $op == slip ]]; then
    [[ $method == POST ]] || error '405 Method Not Allowed' 'Wrong method for op=slip: POST fields batch and purpose=return-review.'
else
    [[ $method == GET ]] || error '405 Method Not Allowed' "Wrong method for op=$op: use GET."
fi
if [[ $op == bulletin ]]; then
    require receipt '^RC-[0-9]+$'
    row=$(awk -F '\t' -v r="${form[receipt]}" '$1==r' "$p/bulletins.tsv")
    [[ -n $row ]] || error '404 Not Found' 'Wrong receipt field: no closing receipt matches.'
else
    require batch '^BA-[0-9]+$'
    row=$(awk -F '\t' -v b="${form[batch]}" '$2==b' "$p/bulletins.tsv")
    [[ -n $row ]] || error '404 Not Found' 'Wrong batch field: no archive batch matches.'
fi
IFS=$'\t' read -r receipt batch day start end desk token <<< "$row"
if [[ $op == bulletin ]]; then
    headers
    printf 'X-Archive-Desk: %s\r\n\r\n' "$desk"
    printf 'Edda Chen, records officer. Reading slips do not move money.\nreceipt=%s\nbatch=%s\nday=%s\nstart=%s\nend=%s\n' "$receipt" "$batch" "$day" "$start" "$end"
    printf 'Next: POST %s?op=slip\nForm fields: batch=%s and purpose=return-review\n' "$base" "$batch"
    printf 'Use Content-Type: application/x-www-form-urlencoded.\nKeep the X-Archive-Desk response header and send it as a request header.\nThe slip returns a reading cookie and a 303 Location. Keep the cookie and follow that link with GET.\n'
    exit 0
fi
[[ -n ${HTTP_X_ARCHIVE_DESK:-} ]] || error '403 Forbidden' 'Missing X-Archive-Desk header: read it from the bulletin response headers.'
[[ $HTTP_X_ARCHIVE_DESK == "$desk" ]] || error '403 Forbidden' 'Wrong X-Archive-Desk header: use the bulletin response value.'
if [[ $op == slip ]]; then
    require purpose '^return-review$'
    printf '%s\n' "$batch" > "$readers/$token"
    printf 'Status: 303 See Other\r\n'
    headers
    printf 'Set-Cookie: reading=%s; Path=/; HttpOnly; SameSite=Lax\r\nLocation: %s?op=reading&batch=%s\r\n\r\nReading slip issued. Follow Location with GET; retain the desk header and reading cookie.\n' "$token" "$base" "$batch"
    exit 0
fi
cookie=
IFS=';' read -r -a cookies <<< "${HTTP_COOKIE:-}"
for part in "${cookies[@]}"; do
    part=${part#"${part%%[![:space:]]*}"}
    if [[ $part == reading=* ]]; then cookie=${part#reading=}; fi
done
[[ -n $cookie ]] || error '403 Forbidden' 'Missing reading cookie: POST op=slip first and retain Set-Cookie.'
[[ $cookie == "$token" && -f $readers/$token ]] || error '403 Forbidden' 'Wrong reading cookie for this batch, or no reading slip has been issued.'
[[ $(cat "$readers/$token") == "$batch" ]] || error '403 Forbidden' 'Wrong reading cookie: the slip belongs to another batch.'
case $op in
    reading)
        headers; printf '\r\n'
        printf 'Edda Chen: your slip is for %s. Send the same desk header and reading cookie on every request.\n' "$batch"
        printf 'rows_url=%s?op=rows&batch=%s\n' "$base" "$batch"
        printf 'Rows are TSV, no headings: refund_id batch deposit posted_at fund state amount_minor.\nOnly CIVIC and exact PAID in the inclusive bulletin window count. PAID_TEST is training.\nFollow each Link header with rel="next" until it is absent. Cursors are stable.\n'
        printf 'Details: GET %s?op=refund&batch=%s&id=REFUND_ID\n' "$base" "$batch"
        printf 'Sessions: GET %s?op=session&batch=%s&id=SESSION_ID\n' "$base" "$batch"
        printf 'Card history: GET %s?op=allocations&batch=%s&badge=BADGE_ID\n' "$base" "$batch"
        ;;
    rows)
        cursor=${form[cursor]:-}
        if [[ -n $cursor ]]; then require cursor '^CU-[0-9]+$'; fi
        page=$(awk -F '\t' -v b="$batch" -v c="$cursor" '$1==b && (c=="" ? $3==1 : $2==c)' "$p/pagination.tsv")
        [[ -n $page ]] || error '400 Bad Request' 'Wrong cursor field: use the previous page Link header, or omit cursor for the first page.'
        IFS=$'\t' read -r _ _ lo hi next <<< "$page"
        headers
        if [[ $next != - ]]; then printf 'Link: <%s?op=rows&batch=%s&cursor=%s>; rel="next"\r\n' "$base" "$batch" "$next"; fi
        printf '\r\n'
        awk -F '\t' -v b="$batch" -v lo="$lo" -v hi="$hi" '$2==b {n++; if(n>=lo && n<=hi) print}' "$p/refunds.tsv"
        ;;
    refund)
        require id '^RF-[0-9]+$'
        detail=$(awk -F '\t' -v b="$batch" -v id="${form[id]}" '$1==b && $2==id' "$p/refund-details.tsv")
        [[ -n $detail ]] || error '404 Not Found' 'Wrong id field: no refund in this batch matches.'
        IFS=$'\t' read -r _ _ relay event lo hi <<< "$detail"
        headers; printf '\r\nrelay=%s\nevent=%s\naudit_from=%s\naudit_through=%s\n' "$relay" "$event" "$lo" "$hi"
        printf 'Find this basename under the local relay/ tree. Use formats.txt to clean the collector damage.\nThen GET %s?op=session&batch=%s&id=SESSION_ID with the desk header and cookie.\n' "$base" "$batch"
        ;;
    session)
        require id '^SS-[0-9]+$'
        detail=$(awk -F '\t' -v b="$batch" -v id="${form[id]}" '$1==b && $2==id' "$p/sessions.tsv")
        [[ -n $detail ]] || error '404 Not Found' 'Wrong id field: no session in this batch matches.'
        IFS=$'\t' read -r _ session badge opened closed confirmation <<< "$detail"
        headers; printf '\r\nbatch=%s\nsession=%s\nbadge=%s\nopened_at=%s\nclosed_at=%s\nconfirmation=%s\n' "$batch" "$session" "$badge" "$opened" "$closed" "$confirmation"
        printf 'CONFIRMED uses a personal card code; FAILED is only an attempt.\nCheck opened_at <= payment < closed_at, or a dash for no close.\nNext: GET %s?op=allocations&batch=%s&badge=%s\n' "$base" "$batch" "$badge"
        ;;
    allocations)
        require badge '^B-[0-9]+$'
        detail=$(awk -F '\t' -v b="$batch" -v badge="${form[badge]}" 'BEGIN {OFS="\t"} $1==b && $3==badge {print $2,$3,$4,$5,$6,$7}' "$p/assignments.tsv")
        [[ -n $detail ]] || error '404 Not Found' 'Wrong badge field: no card history in this batch matches.'
        headers; printf '\r\n%s\n' "$detail"
        ;;
esac
CGI
chmod 750 "$www/desk.cgi"

# Learners may keep scratch work beside the evidence. Only sealed file content
# matters; parent directories are writable and their ownership is not graded.
chown -R learner:learner "$c"
find "$c" -type d -exec chmod 755 {} +
find "$c" -type f -exec chown root:root {} + -exec chmod 644 {} +
chown root:caseweb /var/lib/quay-archive "$p" /srv/quay-archive "$www"
chmod 750 /var/lib/quay-archive "$p" /srv/quay-archive "$www"
chown root:caseweb "$p"/*.tsv "$www"/*
chmod 644 "$p"/*.tsv "$www/index.html"
chown -R caseweb:caseweb /run/quay-archive
chmod 700 /run/quay-archive /run/quay-archive/readers
find "$c" "$p" -type f -print0 | sort -z | xargs -0 sha256sum > "$state/manifest"
chmod 600 "$state/manifest"

cat > /etc/quay-archive.conf <<'CONF'
server.modules = ( "mod_cgi" )
server.bind = "127.0.0.1"
server.port = 8787
server.document-root = "/srv/quay-archive/www"
index-file.names = ( "index.html" )
mimetype.assign = ( ".html" => "text/html; charset=utf-8" )
# The CGI is executable, so no interpreter is needed. Its source is never sent.
cgi.assign = ( ".cgi" => "" )
CONF

cat > /etc/systemd/system/quay-archive.service <<'UNIT'
[Unit]
Description=Nacre Quay archive reading desk
After=network.target
[Service]
Type=simple
User=caseweb
Group=caseweb
RuntimeDirectory=quay-archive
RuntimeDirectoryMode=0700
RuntimeDirectoryPreserve=restart
ExecStartPre=/usr/bin/mkdir -p /run/quay-archive/readers
ExecStart=/usr/sbin/lighttpd -D -f /etc/quay-archive.conf
Restart=on-failure
[Install]
WantedBy=multi-user.target
UNIT
systemctl disable --now lighttpd.service >/dev/null 2>&1 || true
systemctl daemon-reload
systemctl enable --now quay-archive.service >/dev/null 2>&1
# Wait only for the listener, not for a second puzzle validation pass.
url=$(sed -n 's/^Entry: //p' "$c/cash-close.txt")
for i in {1..20}; do
    if curl -fsS "$url" >/dev/null; then exit 0; fi
    sleep 0.1
done
echo 'The archive reading desk did not start.'
exit 1
