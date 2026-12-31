#!/usr/bin/env bash
# SPOILER: builds one market morning, with one unauthorized change in it.
#
# Stage (place)       Clue -> next place               Distraction                       Way in
# 1 complaints        which stall's kiosk says zero    the loudest stall complains of    filter, count per
#                                                      other things; a booked test       stall (uniq -c)
# 2 kiosk roll        first bad ticket; the panel was  the same card opened it earlier,  first match with
#                     opened with a coloured card      to change the paper               lines before it
# 3 card book         who had that card out then       other holders of the same card    clean a damaged
#                                                      that day                          copy (tr, sed)
# 4 statements        lent it on: bandaged thumb, job  the holder looks guilty; a sure   a file per person
#                     sheet for that kiosk             witness names an honest tester
# 5 job sheets        that hour's sheet -> a crew      same kiosk on another day or      grep -l, several
#                                                      hour, same hour elsewhere         conditions
# 6 crew + first aid  in the crew, thumb bandaged      bandaged later that day; thumbs   join two lists,
#                     by then: three people            in other crews                    filter by time
# 7 radio             everyone calls in each quarter   other people miss other calls;    find what is NOT
#                     hour; one of the three did not   the culprit claims they called    there (comm, grep -v)
#
# 120 people -> crew of 20 -> 3 -> 1. The proof is a missing line.
set -euo pipefail
export LC_ALL=C
case_dir=/home/learner/cases/paper-tide
private=/var/lib/sadcontainers/paper-tide
seed=${LAB_SEED:-$(od -An -N4 -tu4 /dev/urandom | tr -d ' ')}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
rm -rf "$case_dir" "$private"
mkdir -p "$case_dir"/{complaints,kiosks,cards,statements,job-sheets,crews,first-aid,radio,hints} "$private"
mkdir "$work"/{timed,mixed}

# timed/ is sorted by time, mixed/ is shuffled: file order never marks the case.
awk -v seed="$((seed % 1000000000))" -v w="$work" -v c="$case_dir" '
function r(lo,hi) { return lo+int(rand()*(hi-lo+1)) }
function shuffle(a,n, i,j,t) { for(i=n;i>1;i--) {j=r(1,i); t=a[i];a[i]=a[j];a[j]=t} }
function hm(s) { return sprintf("%02d:%02d",int(s/3600),int(s/60)%60) }
function hms(s) { return hm(s) sprintf(":%02d",s%60) }
function timed(file,s,line) { printf "%06d%.9f\t%s\n",s,rand(),line > (w "/timed/" file) }
function mixed(file,line) { printf "%.12f\t%s\n",rand(),line > (w "/mixed/" file) }
function log_(k,s,text) { timed("kiosks." stall[k],s,hms(s) "  " text) }
function panel(k,s,colour,text) { log_(k,s,"panel opened, " colour " card"); log_(k,s+r(9,20),text) }
function complain(s,k,text) { timed("complaints.book",s,hm(s) "  " stall[k] "  " text) }
function slug(i, f) { f=tolower(name[i]); gsub(/ /,"-",f); return f }
function statement(i,text, f) { f=c "/statements/" slug(i) ".txt"; printf "%s\n\n%s\n",name[i],text > f; close(f) }
# The book was scanned badly: letter case, spaces and line ends are damaged.
function book(s,way,colour,i, t) {
  t=hm(s) " | " way " | " colour " card | " name[i]
  if(rand()<0.5) t=toupper(t); else if(rand()<0.5) t=tolower(t)
  if(rand()<0.4) gsub(/ \| /,"|",t); else if(rand()<0.4) gsub(/ \| /,"   |  ",t)
  if(rand()<0.5) t=t "\r"
  timed("cards.book",s,t)
}
function sheet(d,k,from,to,work_,crew_, f) {
  f=c "/job-sheets/" sheet_no[++sheets] ".txt"
  printf "Date:   %s\nKiosk:  %s\nTime:   %s to %s\nCrew:   %s\nWork:   %s\n",date[d],stall[k],hm(from),hm(to),crew[crew_],work_ > f; close(f)
}
BEGIN {
  srand(seed)
  first=r(3,24); date[1]=sprintf("2026-10-%02d",first); date[2]=sprintf("2026-10-%02d",first+1); today=2
  people=120
  split("Amina Bao Salma Luis Mina Kenji Priya Noura Rafael Linh Omar Greta Tariq Ines Pavel Yara Femi Oona Dev Hana",fn," ")
  split("Diallo Tran Haddad Costa Okafor Mori Menon Elmi Silva Pham Novak Berg Khan Duarte Orlov Salem Bello Kelly Rao Sato",ln," ")
  for(i=1;i<=400;i++) pick[i]=i; shuffle(pick,400)
  for(i=1;i<=people;i++) name[i]=fn[1+int((pick[i]-1)/20)] " " ln[1+(pick[i]-1)%20]
  split("fish cheese flower bread fruit tea book hat spice wool",stall," "); shuffle(stall,10)
  split("yellow green red blue white black",colour," "); shuffle(colour,6)
  split("herons plovers gulls terns puffins curlews",crew," "); shuffle(crew,6)
  # 1 did it; 2 and 3 fit but called in; 4 and 5 were bandaged later.
  # People 1-20 are crew 1, 21-40 crew 2, and so on. 21 held the card.
  for(i=1;i<=people;i++) mixed("crews." crew[1+int((i-1)/20)],name[i])
  holder=21; tester=41; witness=61

  q=r(41,47)*900                          # the quarter hour of the change
  opened=q+r(4,25); saved=opened+r(9,20)
  test_from=r(33,35)*900+r(60,300); test_to=test_from+r(200,320)

  # ---- kiosks: 1 went wrong, 2 had a booked test, 3 has the loudest stall ----
  for(k=1;k<=10;k++) {
    counter_no=r(100,400); s=8*3600+r(0,60)
    while(s<14*3600) {
      zero=(k==1 && s>saved) || (k==2 && s>test_from+20 && s<test_to)
      log_(k,s,sprintf("ticket %04d  counter %d",++counter_no,zero ? 0 : r(1,12)))
      s+=r(18,70)
      if(k==1 && s>q+3600) break           # somebody finally pulled the plug
    }
    if(k==1) log_(k,s,"power off")
    for(j=0;j<5;j++) {
      s=r(8*3600+600,14*3600-900)
      if((k==1 && s>q-1500) || (k==2 && s>test_from-300 && s<test_to+300)) continue
      panel(k,s,colour[r(1,6)],"paper roll changed")
    }
  }
  panel(1,q-r(2400,3300),colour[1],"paper roll changed")
  log_(1,opened,"panel opened, " colour[1] " card"); log_(1,saved,"settings saved")
  log_(2,test_from,"panel opened, " colour[2] " card"); log_(2,test_from+20,"settings saved")
  log_(2,test_to-15,"panel opened, " colour[2] " card"); log_(2,test_to,"settings saved")

  # ---- complaints ----
  split("Ticket says counter zero. I have been round twice.;Counter zero? There is no counter zero.;My mother was sent to counter zero. She is ninety and still looking.;Sent to counter zero. I counted from one, to be fair.",zeros,";")
  split("The queue is long.;Somebody stood on my foot and then thanked me.;Not enough bags.;The music is the same song.;Wasps.;I waited, and then I waited at a counter.;Zero patience left, and zero chairs.;The prices went up while I was in the queue.",other,";")
  for(j=0;j<40;j++) complain(saved+r(90,3500),1,zeros[r(1,4)])
  for(j=0;j<6;j++) complain(test_from+r(60,900),2,zeros[r(1,4)])
  for(j=0;j<75;j++) complain(r(8*3600,14*3600),3,other[r(1,8)])
  for(k=1;k<=10;k++) for(j=0;j<18;j++) complain(r(8*3600,14*3600),k,other[r(1,8)])

  # ---- card book: each card has one holder at a time ----
  for(j=1;j<=6;j++) {
    s=8*3600+r(0,900)
    if(j==1) {
      book(s,"out",colour[1],62); book(q-r(3700,4200),"in",colour[1],62)
      book(q-r(3450,3650),"out",colour[1],holder); book(q+r(4000,4400),"in",colour[1],holder)
      book(q+r(4500,4700),"out",colour[1],63); book(q+r(6000,7000),"in",colour[1],63)
    } else if(j==2) {
      book(s,"out",colour[2],tester); book(test_to+r(600,1500),"in",colour[2],tester)
      book(test_to+r(1600,2400),"out",colour[2],64); book(13*3600+r(0,3000),"in",colour[2],64)
    } else for(k=0;k<4;k++) {
      i=r(65,120); book(s,"out",colour[j],i); s+=r(1800,4500); book(s,"in",colour[j],i); s+=r(60,600)
    }
  }

  # ---- job sheets ----
  for(i=1;i<=900;i++) no[i]=i+99; shuffle(no,900); for(i=1;i<=900;i++) sheet_no[i]=no[i]
  split("Change the paper roll and empty the bin.;Clean the glass. Not with the bread cloth.;Oil the door. It has opinions.;Replace the lamp.;Tighten the sign before it chooses somebody.;Practise changing counters, on the bench unit only. Do not touch the market kiosk.",jobs,";")
  sheet(today,1,q-1800,q+1800,jobs[6],1)
  sheet(today,1,q+7200,q+9000,jobs[1],3); sheet(today,1,8*3600,9*3600,jobs[2],4)
  sheet(1,1,q-1800,q+1800,jobs[3],2);     sheet(1,1,q+7200,q+9000,jobs[4],5)
  sheet(today,2,test_from-600,test_to+600,"Test the counter settings on the market kiosk, counter zero included. Put them back.",3)
  sheet(1,2,test_from-600,test_to+600,jobs[5],6)
  for(d=1;d<=2;d++) for(k=2;k<=10;k++) for(j=0;j<4;j++) {s=r(32,50)*900; sheet(d,k,s,s+3600,jobs[r(1,6)],r(1,6))}
  for(k=3;k<=6;k++) sheet(today,k,q-1800,q+1800,jobs[r(1,6)],k-1)

  # ---- first aid ----
  split("wasp, neck, cream;splinter, hand, tweezers;stood on, foot, ice;paper cut, finger, plaster;headache, water and a chair;bread oven, wrist, cold tap",aid,";")
  split("trolley, thumb, bandage;crate lid, thumb, bandage;kiosk door, thumb, bandage",thumb,";")
  for(i=1;i<=5;i++) {s=(i<=3 ? q-r(1500,6500) : q+r(1500,5000)); timed("first-aid.book",s,hm(s) "  " name[i] "  " thumb[r(1,3)])}
  for(j=0;j<14;j++) {s=r(8*3600,14*3600); timed("first-aid.book",s,hm(s) "  " name[42+j*5] "  " thumb[r(1,3)])}
  for(j=0;j<70;j++) {s=r(8*3600,14*3600); timed("first-aid.book",s,hm(s) "  " name[r(6,people)] "  " aid[r(1,6)])}

  # ---- radio: everybody calls in on the quarter hour, or should ----
  split("all quiet;still raining on this side;at my post;nothing to report, again;send tea;somebody has lost a shoe",say,";")
  for(d=1;d<=2;d++) for(s=8*3600;s<=14*3600;s+=900) for(i=1;i<=people;i++) {
    miss=(rand()<0.03)
    if(d==today && s==q) {
      # Two unbandaged crew mates are silent too, and some of the others.
      if(i==1 || i==9 || i==14) miss=1; else if(i<=20 || i==holder) miss=0
    } else if(i==1) miss=0
    if(d==today && i==2 && s==q-1800) miss=1
    if(d==today && i==3 && s==q+900) miss=1
    if(miss) continue
    text=say[r(1,6)]; if(d==today && s==q && i==holder) text="up the clock tower, both hands on the rope"
    timed("radio." date[d],s,hm(s) "  " name[i] ": " text)
  }

  # ---- statements ----
  split("At my post all morning. I called in every quarter of an hour, like everybody. Listen to the radio.;Behind the bread stall. Not for the bread. Fine, for the bread.;Carrying chairs. There are never enough chairs, and all of them are heavy.;Looking for the owner of a shoe.;I was in the queue. I am still quite near the queue.;In the store room, counting. I will not say what I counted to.",where,";")
  split("I have nothing against numbers.;Kiosks have never liked me.;I would check the wasps.;I heard shouting, but it is a market.;I am told I was helpful.",remark,";")
  for(i=1;i<=people;i++) if(i!=holder && i!=witness) statement(i,where[i<=5 ? 1 : r(1,6)] "\n" remark[r(1,5)])
  statement(holder,"Yes, I signed for the " colour[1] " card. No, I did not have it all that time.\n\nThe clock tower bell had stuck, so I went up to pull the rope. On the way I met\nsomeone who needed the card, and I lent it to them. I did not catch the name.\nThey had a fresh bandage on one thumb, and they waved a job sheet at me: the\n" stall[1] " kiosk, for that very hour. A sheet is a sheet. I did not read the rest.")
  statement(witness,"It was " name[tester] ". I saw it with my own eyes: panel open, " colour[2] " card,\ntickets coming out with zero on them. At the " stall[2] " stall. I complained at once.")
  printf "%s\n",date[today] > (w "/day")
}'
for f in "$work"/timed/* "$work"/mixed/*; do
  n=${f##*/}
  sort -t $'\t' -k1,1 "$f" | cut -f2- > "$case_dir/${n%%.*}/${n#*.}.txt"
done
day=$(cat "$work/day")

cat > "$case_dir/note.txt" <<NOTE
Inspector Sen, $day

Ten kiosks tell the market which counter to go to. This morning one of
them began sending everybody to counter zero. There is no counter zero. I
checked the building plan twice.

The kiosk was not broken. Somebody told it to do that, and had no business to.

I have collected the papers and left them where they belong, and I have asked
everybody what they were doing. People noticed the trouble before the staff
did, and they wrote it down with feeling. I would begin with the complaints.
NOTE
n=0
while IFS= read -r hint; do
  n=$((n + 1)); base64 <<< "$hint" > "$case_dir/hints/0$n.b64"
done <<'HINTS'
Only some complaints are about the trouble. Pick those out with grep, then count them per stall: awk '{print $2}' | sort | uniq -c. The loudest stall is not always the unlucky one, and one kiosk recovered by itself.
Each kiosk keeps a roll of everything it did. Find its first ticket for the wrong counter: grep -m 1 stops at the first match and -B 5 shows what came just before.
The panel opens with a coloured card, and cards are signed out in a book. The scan is damaged: tr can fix letter case and delete \r, sed can squeeze spaces. A card has several holders in a day; who had it at that minute?
The holder gave a statement, like everybody. Does the radio support where they say they were? Then collect what they noticed: a hand, and a piece of paper.
Job sheets are one file each. grep -l prints only the names of matching files, and xargs grep -l can test those files for the next condition: the kiosk, the date, the hour. Read the whole sheet, down to who was sent.
A crew is twenty people. The first-aid book knows whose thumb was bandaged, and when. grep -F -f LIST FILE keeps the lines that contain any name from a list. A bandage put on afterwards explains nothing.
They all say they called in every quarter of an hour. Take the call nearest to the change, on the right day, and look for the one who is not there. grep -c and comm -23 are good at absence.
HINTS
chown -R learner:learner "$case_dir"
find "$case_dir" -type f -exec chown root:root {} + -exec chmod 0644 {} +
(cd "$case_dir" && find . -type f | sort | xargs sha256sum) > "$private/manifest"
chmod 0700 "$private"
