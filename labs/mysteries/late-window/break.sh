#!/usr/bin/env bash
# SPOILER: builds a payments website and a day of records around one bad refund.
#
# Stage (place)        Clue -> next place               Distraction                      Way in
# 1 the website        sign the visitors' book, wear     page one looks like the whole    curl: POST, cookie,
#                      the badge, turn every page        list                             headers, a loop
# 2 shed + letters     the one paid slip that is not     void and practice refunds; the   grep -o, sort, comm
#                      back and not excused              same number in another colour;
#                                                        a letter that says no
# 3 refund page        paid through the website, at a    -                                curl
#    -> server log     minute; which address paid it     others looked at it; a refused   awk on an access log
#                                                        attempt; a longer number
# 4 leases             which laptop had that address     other laptops had it that day    last match before a time
# 5 laptop, statement  the owner went home early; the    the owner looks guilty           read a card, then a
#    -> doors          room uses it to look up hours                                      person
# 6 server log again   three people looked up their      the same address earlier, when   filter by address and
#    -> timesheets     hours on it around then           it was another laptop            time, curl in a loop
# 7 doors              one of the three was in the       one left just before, one came   state at a moment
#                      room at that minute               just after
#
# The habit of looking up your own hours gives the culprit away.
set -euo pipefail
export LC_ALL=C
c=/home/learner/cases/late-window
p=/var/lib/quay-archive/evidence
www=/srv/quay-archive/www
state=/var/lib/sadcontainers/late-window
seed=${LAB_SEED:-$(od -An -N4 -tu4 /dev/urandom | tr -d ' ')}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
rm -rf "$c" "$p" "$state"
mkdir -p "$c"/{shed,letters,server,laptops,doors,statements,hints} "$p" "$www" "$state"
chmod 700 "$state"
mkdir "$work"/{timed,mixed}

# timed/ is sorted by time, mixed/ is shuffled: file order never marks the case.
awk -v seed="$((seed % 1000000000))" -v w="$work" -v c="$c" '
function r(lo,hi) { return lo+int(rand()*(hi-lo+1)) }
function shuffle(a,n, i,j,t) { for(i=n;i>1;i--) {j=r(1,i); t=a[i];a[i]=a[j];a[j]=t} }
function hm(s) { return sprintf("%02d:%02d",int(s/3600),int(s/60)%60) }
function timed(file,s,line) { printf "%06d%.9f\t%s\n",s,rand(),line > (w "/timed/" file) }
function mixed(file,line) { printf "%.12f\t%s\n",rand(),line > (w "/mixed/" file) }
# The address a laptop has at a time: leases move at fixed, shared moments.
function addr(l,s, k) { for(k=slots;k>1 && s<slot[k];k--) ; return "10.0.4." lease[k,l] }
function hit(s,a,verb,path,code) {
  timed("server.access",s,sprintf("%s - - [%s:%s:%02d +0000] \"%s %s HTTP/1.1\" %d %d",a,logday,hm(s),s%60,verb,path,code,r(140,2900)))
}
function hours(i,s,l) { hit(s,addr(l,s),"GET","/timesheets/" number[i],200) }
function door(room,s,way,i) { timed("doors." room,s,sprintf("%s  %-3s  %s",hm(s),way,name[i])) }
function statement(i,text, f) { f=tolower(name[i]); gsub(/ /,"-",f); f=c "/statements/" f ".txt"; printf "%s\n\n%s\n",name[i],text > f; close(f) }
function slip(i) { return colour[slip_c[i]] " slip " slip_n[i] }
function back(s,what) { timed("shed.returns",s,hm(s) "  " what ", " state_[r(1,6)]) }
function letter(what,decision, f) {
  f=c "/letters/" letter_no[++letters] ".txt"
  printf "About: %s\n\nDear windbreak desk,\n\n%s\n\nDecision: %s\n",what,story[r(1,6)],decision > f; close(f)
}
BEGIN {
  srand(seed)
  first=r(5,26); day=sprintf("2026-09-%02d",first); logday=sprintf("%02d/Sep/2026",first)
  people=80
  split("Amina Bao Salma Luis Mina Kenji Priya Noura Rafael Linh Omar Greta Tariq Ines Pavel Yara Femi Oona Dev Hana",fn," ")
  split("Diallo Tran Haddad Costa Okafor Mori Menon Elmi Silva Pham Novak Berg Khan Duarte Orlov Salem Bello Kelly Rao Sato",ln," ")
  for(i=1;i<=400;i++) pick[i]=i; shuffle(pick,400)
  for(i=1;i<=900;i++) no[i]=i+99; shuffle(no,900)
  for(i=1;i<=people;i++) {
    name[i]=fn[1+int((pick[i]-1)/20)] " " ln[1+(pick[i]-1)%20]; number[i]=no[i]
    printf "%d\t%s\t%d\n",number[i],name[i],r(18,44) > (w "/staff")
  }
  for(i=1;i<=100;i++) letter_no[i]=no[100+i]
  split("east-office west-office loft boathouse",room," "); shuffle(room,4)
  split("heron plover gull tern puffin curlew osprey dunlin avocet knot egret teal",laptop," "); shuffle(laptop,12)
  split("green blue red white",colour," "); shuffle(colour,4)

  # Laptop 1 paid the refund. Laptops 1-3 live in room 1, 4-6 in room 2 and so on;
  # so do people 1-20, 21-40 and so on. Person 4 owns laptop 1.
  slots=5; slot[1]=8*3600
  t=r(55000,58500)                         # the payment: 15:16 to 16:15
  slot[2]=r(36000,37500); slot[3]=r(43000,44500); slot[4]=t-r(3300,4500); slot[5]=t+r(3300,4500)
  for(k=1;k<=slots;k++) {
    for(i=1;i<=12;i++) pool[i]=i+10
    do shuffle(pool,12); while(k>1 && pool[1]==lease[k-1,1])
    for(l=1;l<=12;l++) { lease[k,l]=pool[l]; timed("server.leases",slot[k],hm(slot[k]) "  10.0.4." pool[l] "  given to " laptop[l]) }
  }
  for(l=1;l<=12;l++) {
    owner=(l==1 ? 4 : 20*int((l-1)/3)+5+(l-1)%3)
    f=c "/laptops/" laptop[l] ".txt"
    printf "Name:        %s\nBelongs to:  %s\nLives in:    %s\nCondition:   %s\n",laptop[l],name[owner],room[1+int((l-1)/3)],(rand()<0.5 ? "sand in the keyboard" : "one key missing, not an important one") > f; close(f)
  }

  # ---- refunds: number 1 is the bad one ----
  n=200
  split("sandy;smells of chips;one pole short;folded by an optimist;dry;wet",state_,";")
  split("The wind broke the windbreak. I feel this proves something.;It was last seen going towards Norway.;A dog has it now. It is a large dog.;My brother says he returned it. My brother says many things.;We used it as a sledge. There was no snow.;The sea took it. The sea was very polite.",story,";")
  for(i=1;i<=899;i++) sn[i]=i+99; shuffle(sn,899); for(i=1;i<=9000;i++) rn[i]=i+999; shuffle(rn,9000)
  for(i=1;i<=n;i++) { slip_c[i]=r(1,4); slip_n[i]=sn[i]; rf[i]="RF-" rn[i] }
  # A longer neighbour, so a careless match on the number finds two.
  rf[1]="RF-" r(100,999); rf[2]=rf[1] r(0,9)
  for(i=3;i<=n;i++) if(rf[i]==rf[2]) rf[i]="RF-99999"
  for(i=1;i<=n;i++) {
    s=(i==1 ? t : r(8*3600+900,17*3600)); if(i==2) s=t-r(1200,2400)
    status="paid"; if(i>=171 && i<=182) status="void"; if(i>=183 && i<=194) status="practice"
    l=(i==1 ? 1 : r(2,12))
    printf "%06d\t%s\t%s\t%s\t%d.00\t%s\n",s,rf[i],hm(s),slip(i),4*r(3,12),status > (w "/refunds")
    a=addr(l,s)
    hit(s-r(8,50),a,"GET","/payments/" rf[i],200)
    hit(s,a,"POST","/payments/" rf[i] "/" (status=="paid" ? "pay" : status),200)
    # Colleagues look at each other\047s refunds, and some try to pay one twice.
    if(i==1 || rand()<0.4) {k=s-r(200,2400); hit(k,addr(r(2,12),k),"GET","/payments/" rf[i],200)}
    if(i==1 || rand()<0.2) {k=s+r(200,2400); hit(k,addr(r(2,12),k),"GET","/payments/" rf[i],200)}
    if(i==1 || rand()<0.15) {k=s-r(100,1500); hit(k,addr(r(2,12),k),"POST","/payments/" rf[i] "/pay",403)}
    if(status!="paid" && rand()<0.5) continue
    if(i==1) letter(slip(i),"no refund. The desk is sorry, but not that sorry.")
    else if(status=="paid" && i%7==0) letter(slip(i),"refund. The desk accepts this.")
    else if(status=="paid") back(r(8*3600,s),slip(i))
    else if(rand()<0.5) letter(slip(i),"no refund. The desk is sorry, but not that sorry.")
    # The same number in another colour is another windbreak.
    if(i==1 || rand()<0.5) back(r(8*3600,17*3600),colour[1+slip_c[i]%4] " slip " slip_n[i])
  }

  # ---- hours looked up: 1 paid it; 2 left just before, 3 came just after ----
  hours(2,t-r(1000,1200),1); hours(1,t+r(90,200),1); hours(3,t+r(800,1000),1)
  hours(4,slot[4]+r(100,600),1)
  # Everybody does it, on whatever laptop is in their room.
  for(i=1;i<=people;i++) for(k=0;k<3;k++) {
    s=r(8*3600+600,17*3600); l=3*int((i-1)/20)+r(1,3)
    if(l==1 && s>t-4600 && s<t+4600) l=2   # keep that stretch to the three
    hours(i,s,l)
  }
  for(k=0;k<900;k++) {s=r(8*3600,17*3600); hit(s,addr(r(1,12),s),"GET",(rand()<0.5 ? "/" : "/payments?page=" r(1,5)),200)}

  # ---- doors ----
  for(i=1;i<=people;i++) {
    g=room[1+int((i-1)/20)]
    if(i==1)      { door(g,t-r(2000,2500),"in",i);  door(g,t+r(1500,2000),"out",i) }
    else if(i==2) { door(g,t-r(1900,2400),"in",i);  door(g,t-r(300,600),"out",i) }
    else if(i==3) { door(g,t+r(300,600),"in",i);    door(g,t+r(1500,2400),"out",i) }
    else if(i==4) { door(g,8*3600+r(0,900),"in",i); door(g,t-r(1500,1900),"out",i) }
    if(i<=4) { if(i!=4) {s=8*3600+r(0,1800); door(g,s,"in",i); door(g,s+r(3600,12000),"out",i)}; continue }
    s=8*3600+r(0,5400)
    while(s<17*3600) { door(g,s,"in",i); s+=r(1200,9000); door(g,s,"out",i); s+=r(900,7200) }
  }

  # ---- statements ----
  split("Out getting chips. There was a queue. There were chips.;In the boathouse, naming a boat. It is called Boat.;Counting poles. Poles look alike.;On the quay, holding a rope for somebody. They have not come back.;At my desk, being trusted with money.;I had left the room by then. I am nearly sure.",where,";")
  split("I check my hours a lot. They never improve.;I like windbreaks. I like wind less.;Refunds are not my department. Nothing is.;Somebody keeps taking the good stapler.",remark,";")
  for(i=1;i<=people;i++) if(i!=4) statement(i,where[i<=3 ? 6 : r(1,6)] "\n" remark[r(1,4)])
  statement(4,"I went home early. It was going to rain, and then it did.\n\nMy laptop stayed on the desk. It always does. The password is on a sticker, on\nthe laptop, so that I do not forget it. Everybody in the room uses it to look\nup their hours. I have never seen the harm in that.")
  printf "%s\n",day > (w "/day")
}'
for f in "$work"/timed/*; do n=${f##*/}; sort -t $'\t' -k1,1 "$f" | cut -f2- > "$work/out"
  case $n in server.access) dest=server/access.log ;; server.leases) dest=server/leases.txt ;; *) dest=${n%%.*}/${n#*.}.txt ;; esac
  cp "$work/out" "$c/$dest"
done
sort "$work/refunds" | cut -f2- > "$p/refunds.tsv"
sort "$work/staff" > "$p/staff.tsv"
day=$(cat "$work/day")
od -An -N8 -tx1 /dev/urandom | tr -d ' \n' > "$p/badge"

cat > "$c/note.txt" <<NOTE
Inspector Sen, $day

A windbreak costs a deposit. Bring it back to the shed, or write the desk a
very good letter, and the deposit comes home. Today the desk paid one back
for neither. The desk says this is impossible, and has shown me the form that
makes it impossible.

I have collected the papers and asked everybody where they were when the money
left. The payments themselves I could not carry. They live on the desk's own
website, http://127.0.0.1:8787/, and I would begin by reading its front door.
NOTE
n=0
while IFS= read -r hint; do
  n=$((n + 1)); base64 <<< "$hint" > "$c/hints/0$n.b64"
done <<'HINTS'
curl -d sends a form, -c saves the badge you are given in a file and -b shows it again. curl -i prints the small print (the headers) above a page. A loop can turn the pages: keep them all in one file.
Only a paid refund costs money. Every place writes a slip the same way, colour and number, so grep -oE pulls them out and comm compares the lists. Read how a letter ends before you count it as an excuse.
Every refund has a page of its own on the website. If nobody stood at the counter, the website did the work, and its server keeps a log. Looking is GET, paying is POST, and the number after the request says whether it worked. Match the whole refund number.
The log knows an address, not a machine. Addresses are handed out again during the day: which laptop had this one last, before the payment?
The laptop's card says whose it is and where it lives. Read what the owner says, then let the doors confirm it. A laptop is not a pair of hands.
People told you what that laptop is used for. The log shows it: same address, a little before and after the payment. A staff number has a page on the website too. Remember when the address changed hands.
Three people used it around then, and all three say they had left. The room's door was counting: go through it up to that minute and see who went in and had not come out.
HINTS

cat > "$www/desk.cgi" <<'CGI'
#!/usr/bin/env bash
# The payments desk website: every address on the site ends up here.
set -euo pipefail
export LC_ALL=C
p=/var/lib/quay-archive/evidence
answer() { # status, extra headers, then the page on stdin
    printf 'Status: %s\r\nContent-Type: text/plain; charset=utf-8\r\n%b\r\n' "$1" "$2"
    cat
    exit 0
}
path=${REQUEST_URI%%\?*}
query=; [[ $REQUEST_URI == *\?* ]] && query=${REQUEST_URI#*\?}
badge=$(cat "$p/badge")

if [[ $path == / ]]; then
    answer '200 OK' '' <<'PAGE'
QUAY WORKS PAYMENTS DESK

Visitors sign the visitors' book before anything else. It is at /visitors,
and it wants your name. (It is a form. We are a desk. We like forms.)
You will be given a badge. Show it every time, we forget faces.

Today's refunds are at /payments. The list is long. Each page says where the
next one is, but only in the small print at the top, which nobody reads.
PAGE
fi
if [[ $path == /visitors ]]; then
    [[ $REQUEST_METHOD == POST ]] || answer '405 Method Not Allowed' 'Allow: POST\r\n' <<< 'The book is for writing in, not for reading.'
    body=$(head -c 500)
    [[ $body =~ (^|&)name=[^\&]+ ]] || answer '400 Bad Request' '' <<< 'You signed, but the line for your name is empty.'
    answer '201 Created' "Set-Cookie: badge=$badge; Path=/\r\n" <<< 'Thank you. Here is your badge. Please do not eat it, it is not that kind of cookie.'
fi
if ! [[ "; ${HTTP_COOKIE:-};" == *"; badge=$badge;"* ]]; then
    answer '401 Unauthorized' '' <<< 'No badge. The visitors'"'"' book is by the front door.'
fi
[[ $REQUEST_METHOD == GET || $REQUEST_METHOD == HEAD ]] || answer '403 Forbidden' '' <<< 'Visitors may look. Visitors may not touch.'
if [[ $path == /payments ]]; then
    page=1
    if [[ $query =~ (^|&)page=([0-9]{1,3})(&|$) ]]; then page=$((10#${BASH_REMATCH[2]})); fi
    pages=$((($(wc -l < "$p/refunds.tsv") + 39) / 40))
    ((page >= 1 && page <= pages)) || answer '404 Not Found' '' <<< 'There is no such page.'
    link=; ((page == pages)) || link="Link: </payments?page=$((page + 1))>; rel=\"next\"\r\n"
    answer '200 OK' "$link" < <(sed -n "$((page * 40 - 39)),$((page * 40))p" "$p/refunds.tsv" |
        awk -F '\t' '{printf "%-9s %s  %-15s  %6s  %s\n",$1,$2,$3,$4,$5}')
fi
if [[ $path =~ ^/payments/(RF-[0-9]+)$ ]]; then
    row=$(awk -F '\t' -v id="${BASH_REMATCH[1]}" '$1==id' "$p/refunds.tsv")
    [[ -n $row ]] || answer '404 Not Found' '' <<< 'No refund has that number.'
    IFS=$'\t' read -r id at slip amount status <<< "$row"
    answer '200 OK' '' <<PAGE
Refund:   $id
Deposit:  $slip
Amount:   $amount
State:    $status
Time:     $at
Counter:  nobody. This was done through the website.
PAGE
fi
if [[ $path =~ ^/timesheets/([0-9]+)$ ]]; then
    row=$(awk -F '\t' -v id="${BASH_REMATCH[1]}" '$1==id' "$p/staff.tsv")
    [[ -n $row ]] || answer '404 Not Found' '' <<< 'Nobody has that staff number.'
    IFS=$'\t' read -r id name hours <<< "$row"
    answer '200 OK' '' <<PAGE
Staff number:  $id
Name:          $name
Hours so far:  $hours
PAGE
fi
answer '404 Not Found' '' <<< 'There is nothing here but wind.'
CGI

chown -R learner:learner "$c"
find "$c" -type f -exec chown root:root {} + -exec chmod 644 {} +
chown -R root:caseweb /var/lib/quay-archive /srv/quay-archive
chmod 750 /var/lib/quay-archive "$p" /srv/quay-archive "$www" "$www/desk.cgi"
chmod 640 "$p"/*
find "$c" "$p" -type f -print0 | sort -z | xargs -0 sha256sum > "$state/manifest"

cat > /etc/quay-archive.conf <<'CONF'
server.modules = ( "mod_rewrite", "mod_cgi" )
server.bind = "127.0.0.1"
server.port = 8787
server.document-root = "/srv/quay-archive/www"
# One script answers every address; it reads the original one from REQUEST_URI.
url.rewrite-once = ( "^/" => "/desk.cgi" )
cgi.assign = ( ".cgi" => "" )
CONF
cat > /etc/systemd/system/quay-archive.service <<'UNIT'
[Unit]
Description=Quay Works payments desk website
After=network.target
[Service]
User=caseweb
Group=caseweb
ExecStart=/usr/sbin/lighttpd -D -f /etc/quay-archive.conf
Restart=on-failure
[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now quay-archive.service >/dev/null 2>&1
for _ in {1..50}; do
    if curl -fsS http://127.0.0.1:8787/ >/dev/null 2>&1; then exit 0; fi
    sleep 0.1
done
echo 'The payments website did not start.'
exit 1
