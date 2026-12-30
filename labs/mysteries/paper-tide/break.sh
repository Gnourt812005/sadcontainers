#!/usr/bin/env bash
# SPOILER: builds a working market day around one misused bench order.
set -euo pipefail
export LC_ALL=C
case_dir=/home/learner/cases/paper-tide
private=/var/lib/sadcontainers/paper-tide
seed=${LAB_SEED:-$(od -An -N4 -tu4 /dev/urandom | tr -d ' ')}
seed=$((seed % 1000000000))
rm -rf "$case_dir" "$private"
mkdir -p "$case_dir"/{telemetry,exports,collector,access,registry,people,orders,hints,interviews} "$private"
# Pre-create a small archive grid; no process is needed for an individual row.
mkdir -p "$case_dir"/exports/cabinet-{1..4}/shelf-{1..4}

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
        emit(d "/registry/issued.tsv",c OFS card OFS employee[person] OFS from)
        if (until!="-") emit(d "/registry/revoked.tsv",c OFS until)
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
        emit(d "/orders/" o ".tsv",o OFS kiosk[k] OFS setting OFS env OFS stamp(from) OFS stamp(until))
    }
    function interview(slot,duty,a,b,c,e,f,   path,p) {
        path=sprintf("%s/interviews/%02d.txt",d,slot); p=name[slot] ": "
        emit(path,name[slot] " - " duty)
        emit(path,"Inspector Sen: How was the shift?"); emit(path,p a)
        emit(path,"Inspector Sen: Any friction at work?"); emit(path,p b)
        emit(path,"Inspector Sen: Anything I should ask about?"); emit(path,p c)
        emit(path,"Inspector Sen: Where is that recorded?"); emit(path,p e)
        emit(path,"Inspector Sen: Anything to add?"); emit(path,p f)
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
            emit(d "/people/" employee[i] ".txt","Employee=" employee[i] "\nName=" name[i] "\nDepartment=Market Works")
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
            auditPath[k]=sprintf("%s/exports/cabinet-%d/shelf-%d/audit-%s.tsv",d,1+int(rand()*4),1+int(rand()*4),kiosk[k])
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
            for (n=sessionHead[t];n;n=sessionNext[n]) emit(d "/access/sessions.tsv",sessionLine[n])
            for (n=auditHead[t];n;n=auditNext[n]) {
                k=auditKiosk[n]; emit(auditPath[k],auditLine[n])
                emit(d "/collector/request-spool.txt",spoolLine[n])
                if (n in retry) emit(d "/collector/request-spool.txt",retry[n])
                if (live[n]) { currentRevision[k]=auditRevision[n]; currentSetting[k]=auditSetting[n] }
            }
            for (n=jobHead[t];n;n=jobNext[n]) {
                k=jobKiosk[n]
                if (currentSetting[k]=="NORMAL") lastGood[k]=stamp(t)
                emit(d "/telemetry/jobs.tsv",jobID[n] OFS kiosk[k] OFS stamp(t) OFS lastGood[k] OFS currentRevision[k] OFS currentSetting[k])
            }
        }
        # Even a quiet cabinet has its one documented export.
        for (k=1;k<=40;k++) { printf "%s", "" >> auditPath[k]; close(auditPath[k]) }
        interview(1,"Market desk",
            "The queue went round the complaint box. Good planning, in a way.",
            "Controls calls a ticket a successful output. I call it a small promise.",
            "I muted the desk bell. People can complain without percussion.",
            "The print jobs have the times. My memory has lunch in the middle.",
            "All four of us use the controls. None of us owns the queue.")
        interview(2,"Printer controls",
            "The printer followed instructions. That is the usual trouble.",
            "The desk wants a button marked Make Everyone Happy. I quoted for it.",
            "I keep old control settings. Scheduling calls that a private archive.",
            "The equipment exports distinguish a preview from a completed write.",
            "Cards move between duties. The registry should know more than gossip.")
        interview(3,"Equipment testing",
            "A rehearsal should finish before the audience arrives.",
            "Scheduling books the bench as if it were a quiet seaside cottage.",
            "I have sent a counter-zero test while customers were waiting nearby.",
            "Orders say where a test belongs. The live and bench controls look alike.",
            "A test ticket makes a poor apology. I have tried.")
        interview(4,"Service scheduling",
            "The form has a box for everything except a crowd.",
            "Testing treats a booked hour as a suggestion. I keep the suggestions.",
            "I move work between slots without calling the desk every time.",
            "Read the order times. A real order can still be used badly.",
            "The card cupboard has a sign-out system. The registry is the tidy version.")
        emit(d "/interviews/05.txt","Tomi Bell - Queue attendant\nInspector Sen: What happened?\nTomi Bell: Everyone went to zero. Nobody got there.\nInspector Sen: Did you see the controls?\nTomi Bell: No. The desk faces away from progress.\nInspector Sen: Who had access?\nTomi Bell: The four duty staff. The cupboard changes hands.\nInspector Sen: Any advice?\nTomi Bell: Start with the print jobs. Tickets remember the time.\nInspector Sen: Anything else?\nTomi Bell: Please do not put this interview in the queue.")
        print day,firstBad
    }'
)
IFS=$'\t' read -r evidence_date first_bad <<< "$opening"
cat > "$case_dir/incident.txt" <<NOTE
Inspector Leila Sen - Market Works Office
Date: $evidence_date
First bad print: $first_bad

The queue has become a circle. The complaint box is now inside it.
There is no counter zero. I checked the building plan twice.
Start with telemetry/jobs.tsv and trace the change behind this ticket.
Find who made the unauthorized production change.
The four duty staff have left interviews. Reading them is optional.

Leave /home/learner/verdict.txt with these three keys:
culprit: FULL NAME
apply_trace: TRACE IDENTIFIER
badge: BADGE IDENTIFIER

Keep the case records unchanged. Scratch notes are welcome.
Open a hint: base64 -d /home/learner/cases/paper-tide/hints/01.b64
Hints run from 01 to 04. Later numbers are more direct.

I kept the tickets. Nobody has asked for them back.
NOTE
cat > "$case_dir/formats.txt" <<'FORMATS'
Market export notes

Tables use tabs, have no headers, and contain no tabs inside fields.
Timestamps are zero-padded ISO 8601 UTC. Host time does not matter.
Names are unique. Identifiers are case-sensitive except in the collector.
These records cover the whole market shift, including bench work.

telemetry/jobs.tsv
  job, kiosk, printed_at, last_good_at, revision, condition
  Samples occur at the end of a second, after completed writes.
  last_good_at is the latest NORMAL sample, including the row itself.
  To explain a bad sample: last_good_at < write time <= printed_at.

exports/**/audit-<kiosk>.tsv
  timestamp, kiosk, revision, opcode, setting, outcome, trace, work_order
  Each kiosk has one export, somewhere in the cabinets and shelves.
  APPLY[prod] with OK changes the live kiosk. APPLY[bench] is a test.
  Preview, prefixed opcodes, other environments and failures do not apply.
  A revision belongs to a configuration; a write may repeat a revision.

collector/request-spool.txt
  trace=identifier | session=identifier | terminal=identifier
  Arrival order follows audit time. A -RETRY suffix is a separate request.
  CRLF, letter case and ordinary spaces around fields, = and | may vary.
  Token characters are intact. Canonical identifiers are uppercase.

access/sessions.tsv
  timestamp, session, event, badge, outcome, terminal
  IDs are never reused. At most one OPEN succeeds; CLOSE ends use.
  OPEN with OK confirms a card and personal code. Attempts do not.
  One session may carry several writes. Its terminal stays the same.

registry/issued.tsv
  claim, badge, employee, issued_at
registry/revoked.tsv
  claim, revoked_at
  A claim applies [issued_at, revoked_at). No revocation means no end.
  Claims on a card never overlap. The snapshot is after the shift.

people/E-*.txt
  Employee=identifier, Name=full name, Department=department
orders/WO-*.tsv
  order, kiosk, allowed_setting, environment, starts_at, ends_at
  An order permits only that kiosk, setting and environment, within
  its inclusive time bounds. A genuine order is not blanket permission.
FORMATS
# Registry exports follow event time, rather than card construction order.
sort -t $'\t' -k4,4 "$case_dir/registry/issued.tsv" > "$private/issued"
mv "$private/issued" "$case_dir/registry/issued.tsv"
sort -t $'\t' -k2,2 "$case_dir/registry/revoked.tsv" > "$private/revoked"
mv "$private/revoked" "$case_dir/registry/revoked.tsv"
cat <<'HINT' | base64 > "$case_dir/hints/01.b64"
The first bad ticket names a revision. A similar change to another revision cannot explain it.
HINT
cat <<'HINT' | base64 > "$case_dir/hints/02.b64"
The collector damaged presentation, not token characters. Its export note lists every kind of damage.
HINT
cat <<'HINT' | base64 > "$case_dir/hints/03.b64"
The physical card has a history. Ask who held it at the write time.
HINT
cat <<'HINT' | base64 > "$case_dir/hints/04.b64"
comm -23 can remove claims already revoked from claims already issued, once both lists are sorted.
HINT
# Learners can add notes anywhere; only the original contents are sealed.
chown -R learner:learner "$case_dir"
find "$case_dir" -type f -exec chown root:root {} + -exec chmod 0644 {} +
find "$case_dir" -type d -exec chmod 0755 {} +
(cd "$case_dir" && find . -type f | sort | xargs sha256sum > "$private/manifest")
chmod 0700 "$private"
