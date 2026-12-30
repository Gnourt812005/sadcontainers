#!/usr/bin/env bash
# SPOILER: builds a small yard full of records, with one theft in it.
#
# Stage (place)          Clue -> next place               Distraction                      Way in
# 1 yard diary           two club badges; who was on      a "missing moon" that was only   grep -i with
#                        watch gave a statement           cloud, and a paper moon "found"  context
# 2 statements           green van, half a plate, just    a very sure witness with a real  a file per person
#                        after two; a tall driver         blue van and another time
# 3 gate book            plates that fit                  same pattern: other hour, other  regex, one day's
#                                                         day, coming in                   file
# 4 garage               the green one; its trip form     white and grey vans that fit     multi-line cards
#                        was smudged by a left-hander     the plate, on honest jobs        (grep -A)
# 5 clubs + staff cards  in both clubs, tall, left-hand   people who fit all but one       comm, then cards
# 6 statements, canteen  two people left, same alibi;     the culprit did eat there: the   grep by name,
#                        the till knows                   night before, and later          right day and time
#
# Nothing prints this route: each clue mentions a thing, and the folders have
# ordinary names, so the player works out where such a thing is recorded.
set -euo pipefail
export LC_ALL=C
case_dir=/home/learner/cases/quiet-yard
manifest_dir=/var/lib/sadcontainers/quiet-yard
seed=${LAB_SEED:-$(od -An -N4 -tu4 /dev/urandom | tr -d ' ')}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
rm -rf "$case_dir" "$manifest_dir"
mkdir -p "$case_dir"/{yard,statements,gate,garage,clubs,staff,canteen,hints} "$manifest_dir"
mkdir "$work"/{timed,mixed}

# Files under timed/ are sorted by time, files under mixed/ are shuffled, so
# file order never points at the case. "|" becomes a line break at the end.
awk -v seed="$((seed % 1000000000))" -v w="$work" -v c="$case_dir" '
function r(lo,hi) { return lo+int(rand()*(hi-lo+1)) }
function shuffle(a,n, i,j,t) { for(i=n;i>1;i--) {j=r(1,i); t=a[i];a[i]=a[j];a[j]=t} }
function clock(m) { return sprintf("%02d:%02d",int(m/60),m%60) }
function timed(file,m,line) { printf "%04d%.9f\t%s\n",m,rand(),line > (w "/timed/" file) }
function mixed(file,line) { printf "%.12f\t%s\n",rand(),line > (w "/mixed/" file) }
function gate(d,m,way,v) { timed("gate." date[d],m,sprintf("%s  %-3s  %s",clock(m),way,plate[v])) }
function meal(d,m,who) { timed("canteen." date[d],m,sprintf("%s  %-22s %s",clock(m),food[r(1,8)],name[who])) }
function diary(d,m,text) { timed("diary",d*1440+m,date[d] " " clock(m) "|" text "|") }
function card(v,colour,trip) { mixed("vehicles","Plate:   " plate[v] "|Type:    van|Colour:  " colour "|Trip:    " trip "|") }
function statement(i,text, f) {
  f=tolower(name[i]); gsub(/ /,"-",f); f=c "/statements/" f ".txt"
  printf "%s, %s\n\n%s\n",name[i],job[i],text > f; close(f)
}
BEGIN {
  srand(seed)
  people=120; vans=220; first_day=r(3,22)
  for(d=1;d<=5;d++) date[d]=sprintf("2026-09-%02d",first_day+d)
  night=4                                  # the theft: early hours of day 4
  split("Amina Bao Salma Luis Mina Kenji Priya Noura Rafael Linh Omar Greta Tariq Ines Pavel Yara Femi Oona Dev Hana",fn," ")
  split("Diallo Tran Haddad Costa Okafor Mori Menon Elmi Silva Pham Novak Berg Khan Duarte Orlov Salem Bello Kelly Rao Sato",ln," ")
  for(i=1;i<=400;i++) pick[i]=i; shuffle(pick,400)
  split("Rigger,Carpenter,Painter,Electrician,Stores clerk,Cook,Sign writer,Tent hand",jobs,",")
  for(i=1;i<=people;i++) {name[i]=fn[1+int((pick[i]-1)/20)] " " ln[1+(pick[i]-1)%20]; job[i]=jobs[r(1,8)]}
  job[15]="Night watch"; job[16]="Stores clerk"
  split("soup,tea and toast,rice and beans,coffee,noodles,cheese roll,porridge,apple pie",food,",")

  # ---- people: 1 did it, 2 fits as well but was elsewhere ----
  split("choir bowls chess swimming gardening drama",club," "); shuffle(club,6)
  for(i=1;i<=people;i++) {
    tall=(rand()<0.3); left=(rand()<0.15)
    if(i<=2 || (i>=9 && i<=14)) {tall=1; left=1}
    if(i==3 || i==5) {tall=1; left=0}
    if(i==4 || i==6 || i==7) {tall=0; left=1}
    if(i==8 || i==15) {tall=0; left=0}
    mixed("cards",sprintf("Name:    %s|Job:     %s|Height:  %d cm|Writes:  %s hand|",name[i],job[i],tall ? r(188,199) : r(156,182),left ? "left" : "right"))
    in1=(rand()<0.3); in2=(rand()<0.3)
    if(i<=8) in1=in2=1
    else if(i<=14) {in1=i%2; in2=1-in1}     # tall and left-handed, one badge only
    else if(in1 && in2) in1=0
    if(in1) mixed("club." club[1],name[i])
    if(in2) mixed("club." club[2],name[i])
    for(k=3;k<=6;k++) if(rand()<0.3) mixed("club." club[k],name[i])
  }

  # ---- vans: 1 is the one; 2-5 share its half-read plate; 6 is the blue one ----
  letters="BDFGHKLMNPRSTVW"
  pre=substr(letters,r(1,15),1) substr(letters,r(1,15),1); end=r(1,9)
  for(v=1;v<=vans;v++) {
    do {
      if(v<=5) plate[v]=pre "-" r(100,999) end
      else if(v==6) plate[v]=pre "-" r(100,999) (end%9+1)
      else plate[v]=substr(letters,r(1,15),1) substr(letters,r(1,15),1) "-" r(1000,9999)
    } while(plate[v] in used || (v>6 && substr(plate[v],1,2)==pre && plate[v]%10==end%10 && substr(plate[v],7)==end))
    used[plate[v]]=1
  }
  split("green blue white grey red yellow",colours," ")
  split("Bread run. Signed by the driver.;Tent poles to the hill. Signed by the driver.;Laundry. Signed by the driver.;Chairs for the bandstand. Signed by the driver.;Trip form filled in by hand, no name. Coffee ring on it.;Trip form filled in by hand, no name. Ink smudged|         right across the line, the way left-handers do it.",trips,";")
  for(v=7;v<=vans;v++) card(v,colours[r(1,6)],trips[r(1,6)])
  card(1,"green",trips[6]); card(2,"white",trips[3]); card(3,"grey",trips[1])
  card(4,"green",trips[2]); card(5,"green",trips[4]); card(6,"blue",trips[1])

  # ---- gate book, one file per day ----
  left_at=125+r(0,20)                      # 02:05 to 02:25
  for(d=1;d<=5;d++) for(k=1;k<=110;k++) {
    m=r(1,1200); v=r(7,vans)
    gate(d,m,"OUT",v); gate(d,m+r(20,230),"IN",v)
  }
  for(d=1;d<=5;d++) for(v=1;v<=6;v++) if(d!=night) {m=r(420,1000); gate(d,m,"OUT",v); gate(d,m+r(30,200),"IN",v)}
  # The same half plate left at that hour on the night before, too.
  gate(night-1,left_at+r(1,9),"OUT",4); gate(night-1,left_at+r(60,90),"IN",4)
  gate(night,left_at,"OUT",1);          gate(night,left_at+r(110,150),"IN",1)
  gate(night,left_at-r(1,4),"OUT",2);   gate(night,left_at+r(60,200),"IN",2)
  gate(night,left_at+r(2,9),"OUT",3);   gate(night,left_at+r(60,200),"IN",3)
  gate(night,r(800,900),"OUT",4);       gate(night,r(960,1100),"IN",4)
  gate(night-1,r(1300,1400),"OUT",5);   gate(night,left_at+r(1,9),"IN",5)
  gate(night,r(10,30),"OUT",6);         gate(night,r(80,110),"IN",6)

  # ---- canteen till: only 2 was there when the van left ----
  for(d=1;d<=5;d++) {
    for(k=1;k<=170;k++) meal(d,r(1,1430),r(3,people))
    for(i=1;i<=2;i++) if(d!=night) meal(d,r(400,1300),i)
  }
  meal(night-1,left_at+r(0,3),1); meal(night,left_at+r(170,200),1)
  meal(night,left_at+r(0,2),2);   meal(night-1,left_at+r(150,190),2)

  # ---- statements: everyone was asked where they were ----
  split("At home. My cat will confirm it, if there is fish.;Asleep in the tent store. Canvas is warmer than it looks.;In the canteen when that van left, getting something to eat. Ask the till.;Painting the bandstand sign. It says WELCOM. I ran out of board.;On the late bus. It was later than usual.;In the workshop with the radio on. The radio was better company.",where,";")
  split("I know nothing about any crate.;I liked that moon. It never complained.;Is this about the ladder? I can explain the ladder.;I have asked for a torch since June.;Nobody tells the workshop anything.;I would like it noted that I was cooperative.",remark,";")
  for(i=1;i<=people;i++) if(i!=15 && i!=16) statement(i,where[i<=2 ? 3 : r(1,6)] "\n" remark[r(1,6)])
  statement(15,"I was at the gate. The clock had just struck two when a van went out, faster\nthan our vans like to go. It was one of ours, a green one. The plate began\nwith " pre " and ended in " end ". The middle was mud.\n\nI did not see a face. I did see the driver get out to lift the bar and bang\ntheir head on the lamp above it. That lamp hangs at 185 cm. I walk under it.")
  statement(16,"It was a blue van. I am completely sure. It went out not long after midnight,\nplate " plate[6] ", and I said to myself: there goes something.\n\nI did not see what was in it. It smelled of bread, which is suspicious.")

  # ---- yard diary ----
  bay=r(2,9)
  split("Rain. Moved the bunting indoors, where it looks sadder.;Counted the chairs. Same number as yesterday. Recounted, to be sure.;Two tents back from the hill, one of them with a goat in it.|Goat returned to the hill.;Forklift will not reverse. We go round the long way.;Bay doors oiled. They still complain.;New padlock on the paint store. Key is with the paint.;Bandstand roof delivered in the wrong green.;Swept the bays. Found four gloves, all left.;Lent the long ladder. Wrote down to whom. Lost the paper.;Festival committee visited. Nobody was hurt.",daily,";")
  for(d=1;d<=5;d++) for(k=1;k<=24;k++) diary(d,r(360,1300),daily[r(1,10)])
  diary(1,r(500,700),"The portable moon arrived, folded in its crate. Put it in bay " bay ".|It is heavier than it looks from here.")
  diary(3,r(1310,1330),"New trainee ran in to say the moon is missing. We went out to look.|It was cloudy.")
  diary(night,350,"Bay " bay " is empty. The moon was in it at sunset.|The crate was dragged to the van park. On the floor: a scrap of torn pocket|with two badges still pinned to it, one from the " club[1] " club and one from|the " club[2] " club. " name[15] " was on watch and has given a statement.")
  diary(night,r(900,1000),"Somebody has found the moon! It is the paper one from the school play.|Gave it back.")
  printf "%s\n",date[night] > (w "/day")
}'
finish() { sort -t $'\t' -k1,1 "$1" | cut -f2- | tr '|' '\n' > "$2"; }
finish "$work/timed/diary" "$case_dir/yard/diary.txt"
finish "$work/mixed/vehicles" "$case_dir/garage/vehicles.txt"
finish "$work/mixed/cards" "$case_dir/staff/cards.txt"
for f in "$work"/timed/gate.* "$work"/timed/canteen.*; do
  place=${f##*/}; finish "$f" "$case_dir/${place%%.*}/${place#*.}.txt"
done
for f in "$work"/mixed/club.*; do finish "$f" "$case_dir/clubs/${f##*.}.txt"; done
day=$(cat "$work/day")

cat > "$case_dir/note.txt" <<NOTE
Inspector Sen, $day

The portable moon was here at sunset and gone by breakfast. A moon is hard to
hide, so somebody drove it out.

I have collected the yard's papers and left them where they belong. I also
asked every member of staff where they were. Everyone was somewhere.

The yard keeps a diary. It was written before anyone had time to invent
anything, so I would begin there.
NOTE
n=0
while IFS= read -r hint; do
  n=$((n + 1)); base64 <<< "$hint" > "$case_dir/hints/0$n.b64"
done <<'HINTS'
Search the diary for the moon. Entries run over several lines: grep -i -A 4 shows the lines after each match. More than one entry mentions a moon; which one is about the empty bay?
Someone was on watch and gave a statement. Statements are filed under people's names. How sure a witness sounds is not evidence.
A van leaving the yard passes the gate, and the gate has a book for each day. You know how the plate begins and ends: in a regex, [0-9]* stands for the mud. Then use the time and the direction.
Several plates fit. The garage knows what each van looks like: grep -A 4 shows a whole card. Read all of the right one, it says something about the driver.
Two badges, one pocket: who is in both clubs? comm -12 shows what two sorted lists share. Then look those people up on their staff cards. The gate lamp and the trip form each tell you something about the driver.
Two people should be left. Read what each of them said, then check it where they told you to. Same story, one night, one time: only one of them was really there.
HINTS
chown -R learner:learner "$case_dir"
find "$case_dir" -type f -exec chown root:root {} + -exec chmod 0644 {} +
(cd "$case_dir" && find . -type f -print | sort | xargs sha256sum) > "$manifest_dir/manifest"
chmod 0700 "$manifest_dir"
