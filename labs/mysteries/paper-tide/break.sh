#!/usr/bin/env bash
# SPOILER: builds a working market day around one misused bench order.
#
# Stage                 Distraction                              Way in
# 1 bad ticket          six thousand tickets, many at zero       exact field match (awk, grep -w)
#   -> kiosk, revision  during booked tests
# 2 the write -> trace  the longer kiosk number (QK-27/QK-270);  whole-word match, fixed strings,
#                       previews, failures, bench writes         a time window
# 3 trace -> session    a -RETRY of the same trace               clean case, spaces and CRLF (tr, sed)
# 4 session -> badge    a failed login with someone else's card  filter on the outcome
# 5 badge -> person     past and later holders of a shared card  join two lists on time (comm, awk)
# 6 order               a real order, but for the bench          compare every field
#
# The attendant's story is one false trail: that person did set the longer
# kiosk to zero, under a valid order, and holds the shared card today.
set -euo pipefail
export LC_ALL=C
case_dir=/home/learner/cases/paper-tide
private=/var/lib/sadcontainers/paper-tide
seed=${LAB_SEED:-$(od -An -N4 -tu4 /dev/urandom | tr -d ' ')}
seed=$((seed % 1000000000))
rm -rf "$case_dir" "$private"
mkdir -p "$case_dir"/{exports,hints} "$private"

# Each domain has an independent pool, sampled without replacement, then mixed
# by random sort keys. Allocation order cannot predict a neighbouring link.
opening=$(
    awk -v seed="$((seed+11))" '
    function pool(domain, count, prefix, format, limit,   i,n,key) {
        for (i=1; i<=count; i++) {
            do { n=1+int(rand()*limit); key=domain SUBSEP n } while (key in used)
            used[key]=1
            printf "%s\t%.12f\t%s%s\n", domain, rand(), prefix, sprintf(format,n)
        }
    }
    BEGIN {
        srand(seed)
        pool("employee",60,"E-","%05d",99999)
        pool("badge",120,"B-","%04d",9999)
        pool("claim",480,"CL-","%06d",999999)
        pool("job",6500,"JOB-","%06d",999999)
        pool("revision",350,"REV-","%05d",99999)
        pool("trace",1800,"RQ-","%06X",16777215)
        pool("session",150,"SS-","%05d",99999)
        pool("terminal",80,"TM-","%03d",999)
        pool("order",150,"WO-","%05d",99999)
        pool("kiosk",990,"QK-","%d",999)
        split("Amina_Diallo Bao_Tran Carmen_Ruiz Dev_Patel Elif_Kaya Farah_Amin Hana_Sato Imani_Cole Jun_Park Kenji_Mori Lale_Haddad Luis_Costa Mei_Lin Mina_Okafor Noura_Elmi Omar_Hassan Priya_Menon Rafael_Silva Salma_Haddad Sofia_Reyes Tariq_Ali Yara_Nasser Zoya_Khan Ada_Nwosu Binh_Le Cora_Mills Davi_Santos Eren_Demir Fatima_Noor Greta_Lund Hamid_Aziz Ines_Vidal Jaya_Rao Kofi_Mensah Lucia_Rossi Malik_Jones Nadia_Saleh Oona_Kelly Pavel_Novak Quinn_Brooks Rina_Ito Sami_Hakala Talia_Green Uma_Shah Vera_Popov Wei_Chen Xavi_Soler Yuki_Tanaka Zain_Abbas Anika_Roy Bruno_Lima Celia_Martin Dalia_Said Emil_Berg Femi_Adeyemi Gita_Sen Haru_Kato Irina_Petrov Joao_Pires Katya_Ivanov Lina_Das Musa_Bello Noor_Rahman Orla_Byrne Petra_Kovac Ravi_Kumar Sara_Yilmaz Theo_Wong Uyen_Nguyen Valeria_Cruz", names," ")
        for (i=1;i<=70;i++) {
            gsub(/_/," ",names[i])
            printf "name\t%.12f\t%s\n", rand(), names[i]
        }
    }' |
        sort -t $'\t' -k1,1 -k2,2n |
        awk -F '\t' -v OFS='\t' -v d="$case_dir" -v seed="$((seed+29))" '
    # Keep identifiers and timestamps separate from presentation damage.
    function take(domain) { return ids[domain,++used[domain]] }
    function stamp(t,   h,m,s) {
        h=int(t/3600); m=int(t%3600/60); s=t%60
        return sprintf("%sT%02d:%02d:%02dZ",day,h,m,s)
    }
    function emit(path,line) { print line >> path; close(path) }
    function claim(card,person,from,until,   c) {
        c=take("claim")
        emit(d "/issued.tsv",c OFS card OFS employee[person] OFS from)
        if (until!="-") emit(d "/revoked.tsv",c OFS until)
    }
    function rotation(card,first,second,third,fourth,   a,b,c,e,until) {
        a=previous sprintf("T%02d:%02d:%02dZ",8+int(rand()*2),int(rand()*60),int(rand()*60))
        b=previous sprintf("T%02d:%02d:%02dZ",12+int(rand()*3),int(rand()*60),int(rand()*60))
        c=day sprintf("T08:%02d:%02dZ",int(rand()*40),int(rand()*60))
        e=day sprintf("T18:%02d:%02dZ",int(rand()*40),int(rand()*60))
        until="-"; if (rand()<0.3) until=tomorrow "T09:41:17Z"
        claim(card,first,a,b); claim(card,second,b,c)
        claim(card,third,c,e); claim(card,fourth,e,until)
    }
    function session(card,terminal,from,until,   s,n) {
        s=take("session")
        n=++ns; sessionLine[n]=stamp(from-7) OFS s OFS "OPEN" OFS badge[1+int(rand()*120)] OFS "FAILED" OFS terminal
        sessionNext[n]=sessionHead[from-7]; sessionHead[from-7]=n
        n=++ns; sessionLine[n]=stamp(from) OFS s OFS "OPEN" OFS card OFS "OK" OFS terminal
        sessionNext[n]=sessionHead[from]; sessionHead[from]=n
        if (until>0) {
            n=++ns; sessionLine[n]=stamp(until) OFS s OFS "CLOSE" OFS card OFS "OK" OFS terminal
            sessionNext[n]=sessionHead[until]; sessionHead[until]=n
        }
        sessionTerminal[s]=terminal
        return s
    }
    function write(t,k,r,op,setting,outcome,s,o,   n,tr,line) {
        # Only completed production changes affect the live printer state.
        if (op=="APPLY[prod]" && outcome=="OK") {
            while ((k SUBSEP t) in occupied) t++
            occupied[k,t]=1
        }
        n=++nw; tr=take("trace")
        auditLine[n]=stamp(t) OFS kiosk[k] OFS r OFS op OFS setting OFS outcome OFS tr OFS o
        auditKiosk[n]=k; auditRevision[n]=r; auditSetting[n]=setting
        live[n]=(op=="APPLY[prod]" && outcome=="OK")
        auditNext[n]=auditHead[t]; auditHead[t]=n
        line=" trace = " tr " | session = " s " | terminal = " sessionTerminal[s] " "
        if (rand()<0.5) line=tolower(line)
        if (rand()<0.5) line=line "\r"
        spoolLine[n]=line
        if (rand()<0.25) retry[n]="TRACE=" tr "-RETRY | SESSION=" s " | TERMINAL=" sessionTerminal[s]
    }
    function order(o,k,setting,env,from,until) {
        emit(d "/orders.tsv",o OFS kiosk[k] OFS setting OFS env OFS stamp(from) OFS stamp(until))
    }
    BEGIN { srand(seed) }
    { ids[$1,++count[$1]]=$3 }
    END {
        day=sprintf("2026-09-%02d",10+int(rand()*17))
        previous=sprintf("2026-09-%02d",substr(day,9,2)-1)
        tomorrow=sprintf("2026-09-%02d",substr(day,9,2)+1)
        lo=36000+int(rand()*18000); hi=lo+95+int(rand()*155)
        at=lo+16+int(rand()*(hi-lo-35)); badRevision=take("revision")
        culprit=1+int(rand()*4)
        for (i=1;i<=60;i++) {
            employee[i]=take("employee"); name[i]=take("name")
            emit(d "/people.tsv",employee[i] OFS name[i])
        }
        for (i=1;i<=120;i++) badge[i]=take("badge")
        for (i=1;i<=80;i++) terminal[i]=take("terminal")

        # Include an actual whole-value trap, such as QK-27 and QK-270.
        for (i=1;i<=count["kiosk"];i++) {
            candidate=ids["kiosk",i]; number=substr(candidate,4)+0
            if (number>=10 && number<=99) { kiosk[1]=candidate; kiosk[2]="QK-" number*10; break }
        }
        nk=2
        for (i=1;nk<40;i++) {
            candidate=ids["kiosk",i]
            if (candidate!=kiosk[1] && candidate!=kiosk[2] && substr(candidate,4)+0>=10) kiosk[++nk]=candidate
        }
        for (k=1;k<=40;k++) {
            auditPath[k]=sprintf("%s/exports/audit-%s.tsv",d,kiosk[k])
            currentRevision[k]=take("revision"); currentSetting[k]="NORMAL"
            lastGood[k]=stamp(28800)
        }

        # The shared card has two past holders, a shift holder and a later one.
        # Separate personal cards let all four do ordinary work on this shift.
        n=0
        for (i=1;i<=4;i++) if (i!=culprit) holder[++n]=i
        holder[4]=holder[3]; holder[3]=culprit
        rotation(badge[1],holder[1],holder[2],holder[3],holder[4])
        for (i=2;i<=120;i++) {
            person=1+(i-2)%60; n=1+int(rand()*4)
            # Other duty cards have the same kind of evening handover.
            if (i>=62 && n==4) {
                rotation(badge[i],1+int(rand()*60),1+int(rand()*60),person,1+int(rand()*60))
                continue
            }
            # End each historical claim before the next begins. Last holders
            # remain current, with a mixture of open and scheduled end dates.
            for (h=1;h<n;h++) {
                from=previous sprintf("T%02d:%02d:%02dZ",h*4,int(rand()*50),int(rand()*60))
                until=previous sprintf("T%02d:%02d:%02dZ",h*4+2,int(rand()*50),int(rand()*60))
                claim(badge[i],1+int(rand()*60),from,until)
            }
            from=day sprintf("T07:%02d:%02dZ",int(rand()*50),int(rand()*60))
            until="-"; if (rand()<0.3) until=tomorrow "T09:41:17Z"
            claim(badge[i],person,from,until)
        }

        # Four brief, ordered production tests on other kiosks are legitimate.
        for (k=3;k<=6;k++) {
            testStart[k]=32400+int(rand()*21000)
            testEnd[k]=testStart[k]+650+int(rand()*250)
        }
        for (i=1;i<=150;i++) {
            o=take("order"); r=take("revision")
            k=1+int(rand()*40); base=29600+int(rand()*39200)
            env="prod"; setting="NORMAL"
            if (rand()<0.45) {
                env="bench"; setting="CALIBRATE"
                if (rand()<0.35) setting="COUNTER_ZERO"
            }
            if (i==1) { k=1; base=lo-330; env="bench"; setting="CALIBRATE" }
            if (i>=2 && i<=9) {
                k=3+int((i-2)/2); env="prod"
                base=testStart[k]; setting="COUNTER_ZERO"
                if (i%2==1) { base=testEnd[k]; setting="NORMAL" }
            }
            if (i>=10) {
                # Leave each test spell intact, and leave the causal gap clear.
                if (k>=3 && k<=6 && base+260>=testStart[k] && base<=testEnd[k]+260) base=testEnd[k]+500
                if (k==1 && base+260>=lo-20 && base<=hi+30) base=lo-900
                if (k==1 && env=="prod" && base>at) setting="COUNTER_ZERO"
            }
            if (i==10) { k=1; base=lo+2; env="prod"; setting="NORMAL" }
            if (i==11) { k=2; base=at-40; env="prod"; setting="COUNTER_ZERO" }
            if (i==12) { k=1; base=lo-30; env="bench"; setting="COUNTER_ZERO" }
            if (i==13) { k=1; base=hi+35; env="prod"; setting="COUNTER_ZERO" }
            if (i>=61 && i<=64) { env="bench"; setting="COUNTER_ZERO" }
            person=1+(i-1)%60
            # Past and later holders also have genuine nearby activity, using
            # their own cards: another revision, the longer kiosk, bench work.
            if (i==10) person=holder[1]
            if (i==11) person=holder[4]
            if (i==12) person=holder[2]
            card=badge[person+1]
            if (i==1) card=badge[1]
            term=terminal[1+int(rand()*80)]
            finish=base+520+int(rand()*600)
            if (i==1) finish=hi+300
            s=session(card,term,base-90,(i%3==0 || i==1) ? finish : 0)
            order(o,k,setting,env,base-35-int(rand()*80),finish+30+int(rand()*160))
            for (j=0;j<3;j++) {
                t=base+j*65+int(rand()*32)
                if (i==10) t=lo+2+j*3
                # Keep these other revisions before the decisive change.
                write(t,k,r,"APPLY[" env "]",setting,"OK",s,o)
            }
            # A common export pattern: preview and failure next to real writes.
            write(base+20,k,r,"APPLY[" env "]-preview",setting,"OK",s,o)
            write(base+41,k,r,"APPLY[" env "]",setting,"FAILED",s,o)
            if (i==1) {
                write(at,1,badRevision,"APPLY[prod]","COUNTER_ZERO","OK",s,o)
                write(lo+12,1,badRevision,"APPLY[prod]-preview","COUNTER_ZERO","OK",s,o)
                write(lo+27,1,badRevision,"XAPPLY[prod]","COUNTER_ZERO","OK",s,o)
                write(hi+8,1,badRevision,"APPLY[production]","COUNTER_ZERO","FAILED",s,o)
                write(lo-8,1,badRevision,"APPLY[bench]","CALIBRATE","OK",s,o)
            } else {
                # Exporters record the same chatter for ordinary revisions.
                # Neither row count nor opcode rarity singles out the incident.
                alternate=take("revision"); t=base+210+int(rand()*24)
                if (i==10) t=lo+11
                write(t,k,alternate,"APPLY[" env "]",setting,"OK",s,o)
                write(base+170,k,alternate,"APPLY[prod]-preview","COUNTER_ZERO","OK",s,o)
                write(base+190,k,alternate,"XAPPLY[prod]","COUNTER_ZERO","OK",s,o)
                write(base+230,k,alternate,"APPLY[production]","COUNTER_ZERO","FAILED",s,o)
                if (env=="bench") write(base+250,k,alternate,"APPLY[bench]",setting,"OK",s,o)
                else write(base+250,k,alternate,"APPLY[prod]-preview",setting,"OK",s,o)
            }
        }

        # Sample every kiosk throughout the day. The incident samples replace
        # nearby scheduled ones, so these really are last-good and first-bad.
        for (k=1;k<=40;k++) {
            for (t=28800;t<=72000;t+=300) {
                sample=t+int(rand()*75)
                if (sample>72000 || (k==1 && sample>=lo && sample<=hi)) continue
                n=++nj; jobKiosk[n]=k; jobID[n]=take("job")
                jobNext[n]=jobHead[sample]; jobHead[sample]=n
            }
        }
        n=++nj; jobKiosk[n]=1; jobID[n]=take("job"); jobNext[n]=jobHead[lo]; jobHead[lo]=n
        n=++nj; jobKiosk[n]=1; jobID[n]=take("job"); firstBad=jobID[n]; jobNext[n]=jobHead[hi]; jobHead[hi]=n
        # Walk the clock once: logs and collector arrivals are chronological,
        # and telemetry always reflects the last completed production write.
        for (t=28800;t<=72000;t++) {
            for (n=sessionHead[t];n;n=sessionNext[n]) emit(d "/sessions.tsv",sessionLine[n])
            for (n=auditHead[t];n;n=auditNext[n]) {
                k=auditKiosk[n]; emit(auditPath[k],auditLine[n])
                emit(d "/spool.txt",spoolLine[n])
                if (n in retry) emit(d "/spool.txt",retry[n])
                if (live[n]) { currentRevision[k]=auditRevision[n]; currentSetting[k]=auditSetting[n] }
            }
            for (n=jobHead[t];n;n=jobNext[n]) {
                k=jobKiosk[n]
                if (currentSetting[k]=="NORMAL") lastGood[k]=stamp(t)
                emit(d "/jobs.tsv",jobID[n] OFS kiosk[k] OFS stamp(t) OFS lastGood[k] OFS currentRevision[k] OFS currentSetting[k])
            }
        }
        # Even a quiet kiosk has its one documented export.
        for (k=1;k<=40;k++) { printf "%s", "" >> auditPath[k]; close(auditPath[k]) }
        # Everything the witness says is true, and none of it is the answer.
        w=name[holder[4]]; short=substr(kiosk[1],4); long=substr(kiosk[2],4)
        emit(d "/interview.txt","Tomi Bell, queue attendant\n")
        emit(d "/interview.txt","Sen:  Who did this?")
        emit(d "/interview.txt","Bell: " w ". I watched them set a kiosk to counter zero, just before it went wrong.")
        emit(d "/interview.txt","Sen:  Which kiosk?")
        emit(d "/interview.txt","Bell: " long ". Or " short ". It is a small label.")
        emit(d "/interview.txt","Sen:  Anything else?")
        emit(d "/interview.txt","Bell: The shared card. " w " has it. Go and look.")
        print day,firstBad
    }'
)
IFS=$'\t' read -r evidence_date first_bad <<< "$opening"
cat > "$case_dir/incident.txt" <<NOTE
Inspector Sen, Market Works, $evidence_date

One kiosk began printing tickets for counter zero. There is no counter zero.
Start with this ticket in jobs.tsv: it names the kiosk and its configuration.
First bad print: $first_bad

What links to what (fields are in formats.txt):
  jobs.tsv         ticket  -> kiosk, revision, time
  exports/         one audit file per kiosk: revision -> trace and work order
  spool.txt        trace   -> session (this export was damaged on the way)
  sessions.tsv     session -> badge
  issued.tsv, revoked.tsv    badge -> employee, over time
  people.tsv       employee -> name
  orders.tsv       work order -> what it allows

I also spoke to the queue attendant: interview.txt. Certain of everything.
NOTE
cat > "$case_dir/formats.txt" <<'FORMATS'
Tables are tab-separated, without headers. All times are UTC.

jobs.tsv       job, kiosk, printed_at, last_good_at, revision, condition
  The change behind a bad ticket: last_good_at < change <= printed_at.
exports/audit-<kiosk>.tsv
               time, kiosk, revision, operation, setting, outcome, trace, work_order
  Only operation APPLY[prod] with outcome OK changes a live kiosk.
spool.txt      trace=ID | session=ID | terminal=ID
  Damage: letter case, spaces around fields, CRLF. IDs are upper case.
  A trace ending in -RETRY is a different request.
sessions.tsv   time, session, event, badge, outcome, terminal
  OPEN with OK means the card and its personal code were confirmed.
issued.tsv     claim, badge, employee, issued_at
revoked.tsv    claim, revoked_at
  A claim runs from issued_at until just before revoked_at, if it has one.
people.tsv     employee, name
orders.tsv     order, kiosk, setting, environment, starts_at, ends_at
  An order allows only that kiosk, setting and environment, in that time.
FORMATS
# Order by random ID: construction order would put the case at the top.
for f in people orders; do
    sort "$case_dir/$f.tsv" > "$private/$f"
    mv "$private/$f" "$case_dir/$f.tsv"
done
# Registry exports follow event time, rather than card construction order.
sort -t $'\t' -k4,4 "$case_dir/issued.tsv" > "$private/issued"
mv "$private/issued" "$case_dir/issued.tsv"
sort -t $'\t' -k2,2 "$case_dir/revoked.tsv" > "$private/revoked"
mv "$private/revoked" "$case_dir/revoked.tsv"
n=0
while IFS= read -r hint; do
    n=$((n + 1)); base64 <<< "$hint" > "$case_dir/hints/0$n.b64"
done <<'HINTS'
Find the ticket's own line in jobs.tsv with grep. Note the kiosk, the revision, and the two times: the change happened between them.
Open the audit file for exactly that kiosk. Filter by revision and time, then keep only live changes that worked. grep -F treats the brackets in APPLY[prod] as plain text.
Clean spool.txt into a scratch copy first: tr can fix letter case and remove \r, sed can remove the extra spaces. Then match the whole trace.
One session can have several lines in sessions.tsv. Which one shows that the card and code were confirmed?
The card changed hands. List every claim on that badge, look up when each one was revoked, and ask who held it at the time of the change, not who holds it now.
Compare the work order with the change field by field: kiosk, setting, environment, time. This also tests the attendant's story.
HINTS
# Learners can add notes anywhere; only the original contents are sealed.
chown -R learner:learner "$case_dir"
find "$case_dir" -type f -exec chown root:root {} + -exec chmod 0644 {} +
find "$case_dir" -type d -exec chmod 0755 {} +
(cd "$case_dir" && find . -type f | sort | xargs sha256sum > "$private/manifest")
chmod 0700 "$private"
