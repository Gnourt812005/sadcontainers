#!/usr/bin/env bash
# SPOILER: construct the yard records and the journeys that connect them.
set -euo pipefail
export LC_ALL=C
case_dir=/home/learner/cases/quiet-yard
manifest_dir=/var/lib/sadcontainers/quiet-yard
seed=${LAB_SEED:-$(od -An -N4 -tu4 /dev/urandom | tr -d ' ')}
day=$(printf "2026-09-%02d" "$((2 + seed % 27))")
previous=$(printf "2026-09-%02d" "$((1 + seed % 27))")
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
rm -rf "$case_dir" "$manifest_dir"
mkdir -p "$case_dir"/{yard,dispatch,gates,office/passes,interviews,hints} "$manifest_dir"

cat > "$case_dir/yard/shift.txt" <<'NOTE'
Inspector Sen, yard closing note
Evidence date: 2026-09-16
The portable moon is missing. The director has asked the sky to cooperate.
Every loaded crate had one permanent seal. Each scanner file lists each
scanned seal once. Returned seals are a subset of loaded seals. Exactly one
crate is absent; the moon is the only missing store item. There was no
unloading or resealing during this shift. Records cover the whole shift.

Find who took the absent crate out without a permit covering it. Submit
/home/learner/verdict.txt with these three lines and the recorded values:
culprit: FULL NAME
missing_seal: SEAL IDENTIFIER
exit_pass: PASS IDENTIFIER
Optional hints: base64 -d /home/learner/cases/quiet-yard/hints/01.b64
Change 01 to 02, 03 or 04 for later hints. Interviews are optional.
NOTE
sed -i "s/2026-09-16/$day/" "$case_dir/yard/shift.txt"
cat > "$case_dir/formats.txt" <<'NOTE'
Yard export notes
All times are zero-padded ISO 8601 UTC, ending in Z. Identifiers are
case-sensitive. Full names are unique. No text field contains its delimiter.
Records are complete for their stated scope.

Each dispatch block lists seal, date and cart. Each gate row lists time,
cart, action and pass. Each pass block lists its badge and permit. Each
permit block lists its date, seal and state. An ACTIVE permit authorizes
only its listed seal on its listed date. Inbound passes have Permit=none.
Each badge has one current holder.
A pass identifies the badge whose personal code was successfully confirmed;
attempts are not included. Staff blocks list badge, name and employee.
NOTE
printf '%s\n' 'The two scanner lists describe sets. The shift sheet tells you which set can contain the extra seal.' 'A cart number is a whole value. Direction and date belong to the journey.' 'A permit can be real and still permit the wrong thing.' 'sort followed by uniq -u can expose the seal present in only one inventory.' | while IFS= read -r hint; do
  n=$((${n:-0}+1)); printf '%s\n' "$hint" | base64 > "$case_dir/hints/$(printf '%02d' "$n").b64"
done

# Allocate identifiers and carts without replacement within each day.
awk -v seed="$seed" -v w="$work" -v day="$day" -v previous="$previous" '
function shuffle(a,n, i,j,t) { for(i=n;i>1;i--) {j=1+int(rand()*i); t=a[i];a[i]=a[j];a[j]=t} }
function place(a,n,value,slot, i,t) { for(i=1;i<=n;i++) if(a[i]==value) {t=a[slot];a[slot]=a[i];a[i]=t;return} }
function emit(file,line) { printf "%.12f\t%s\n",rand(),line >> (w "/" file) }
BEGIN {
 srand(seed+101)
 split("Amina|Bao|Salma|Luis|Mina|Kenji|Priya|Noura|Rafael|Linh",first,"|")
 split("Diallo|Tran|Haddad|Costa|Okafor|Mori|Menon|Elmi|Silva|Pham",last,"|")
 for(i=1;i<=100;i++) ids[i]=i; shuffle(ids,100)
 for(i=1;i<=40;i++) {n=ids[i]-1; names[i]=first[1+int(n/10)] " " last[1+n%10]}
 for(i=1;i<=9999;i++) ids[i]=i; shuffle(ids,9999)
 for(i=1;i<=1600;i++) seal[i]=sprintf("S-%05d",ids[i])
 for(i=1;i<=9999;i++) ids[i]=i; shuffle(ids,9999)
 for(i=1;i<=3200;i++) pass[i]=sprintf("GP-%05d",ids[i])
 for(i=1;i<=9999;i++) ids[i]=i; shuffle(ids,9999)
 for(i=1;i<=1600;i++) permit[i]=sprintf("PH-%05d",ids[i])
 for(i=1;i<=999;i++) ids[i]=i; shuffle(ids,999)
 for(i=1;i<=40;i++) badge[i]=sprintf("B-%03d",ids[i])
 for(i=1;i<=9999;i++) ids[i]=i; shuffle(ids,9999)
 for(i=1;i<=40;i++) employee[i]=sprintf("E-%05d",ids[i])
 culprit=1+int(rand()*4)
 for(i=1;i<=4;i++) role[i]=(culprit+i-2)%4+1
 split("Stock counts|Cart movements|Festival loans|Returns desk",duty,"|")
 for(i=1;i<=40;i++) {
   emit("staff","Badge=" badge[i] "|Name=" names[i] "|Employee=" employee[i] "|")
   if(i<=4) printf "%s\n%s\n",names[i],duty[i] > (w "/person" i)
 }
 # The shorter cart has a real longer-numbered neighbour on both days.
 shortcart=10+int(rand()*80); longcart=10*shortcart+int(rand()*10)
 for(i=1;i<=990;i++) carts[i]=i+9
 shuffle(carts,990); place(carts,990,shortcart,1); place(carts,990,longcart,2)
 for(i=1;i<=800;i++) current[i]=carts[i]
 shuffle(carts,990); place(carts,990,shortcart,1); place(carts,990,longcart,2)
 for(i=1;i<=800;i++) prior[i]=carts[i]
 for(i=1;i<=1600;i++) {
   today=(i<=800); idx=(today ? i : i-800)
   date=(today ? day : previous); c=sprintf("C-%d",today ? current[idx] : prior[idx])
   if(today) {emit("loaded",seal[i]); if(idx!=1) emit("returned",seal[i])}
   emit("dispatch" (1+int(rand()*3)),"seal=" seal[i] "|date=" date "|cart=" c "|")
   # Each movement gets its own pass. Routine assignments include all staff.
   out_holder=1+(i-1)%40; in_holder=1+(i+12)%40
   if(today && idx==1) {out_holder=role[1]; in_holder=role[2]}
   if(!today && idx==1) out_holder=role[3]
   if(today && idx==2) out_holder=role[4]
   covered=(today && idx==1 ? seal[2] : seal[i])
   emit("permits","Permit=" permit[i] "|Valid_date=" date "|Seal=" covered "|State=ACTIVE|")
   emit("pass" (1+i%2),"Pass=" pass[2*i-1] "|Badge=" badge[out_holder] "|Permit=" permit[i] "|")
   emit("pass" (1+(i+1)%2),"Pass=" pass[2*i] "|Badge=" badge[in_holder] "|Permit=none|")
   outtime=sprintf("%sT%02d:%02d:%02dZ",date,8+int(rand()*8),int(rand()*60),int(rand()*60))
   intime=sprintf("%sT%02d:%02d:%02dZ",date,16+int(rand()*8),int(rand()*60),int(rand()*60))
   print outtime " cart=" c " action=OUT pass=" pass[2*i-1] >> (w "/events")
   print intime " cart=" c " action=IN pass=" pass[2*i] >> (w "/events")
 }
}'
# Sort whole blocks by random keys; the gate export is ordered by time.
for item in loaded returned dispatch1 dispatch2 dispatch3 pass1 pass2 permits staff; do
  sort -t $'\t' -k1,1 "$work/$item" | cut -f2- | tr '|' '\n' > "$work/$item.out"
done
sort "$work/events" > "$work/events.out"
cp "$work/loaded.out" "$case_dir/yard/loaded.seals"
cp "$work/returned.out" "$case_dir/yard/returned.seals"
cp "$work/events.out" "$case_dir/gates/events.log"
cp "$work/dispatch1.out" "$case_dir/dispatch/north.txt"
cp "$work/dispatch2.out" "$case_dir/dispatch/south.txt"
cp "$work/dispatch3.out" "$case_dir/dispatch/annex.txt"
cp "$work/pass1.out" "$case_dir/office/passes/main.txt"
cp "$work/pass2.out" "$case_dir/office/passes/annex.txt"
cp "$work/permits.out" "$case_dir/office/permits.txt"
cp "$work/staff.out" "$case_dir/office/staff.txt"
# The speaker label follows the duty, regardless of the randomly selected name.
for i in 1 2 3 4; do
  mapfile -t person < "$work/person$i"
  name=${person[0]}; duty=${person[1]}
  file="$case_dir/interviews/0$i.txt"
  printf '%s — %s\n' "$name" "$duty" > "$file"
  case $i in
    1) cat >> "$file" <<NOTE
Sen: Did you count the crates?
$name: Twice. The counts disagreed.
Sen: Why did you leave the count room?
$name: I took a cart. The stock count can wait for a wheel.
Sen: Is there a problem with dispatch?
$name: Dispatch calls my totals imaginative. I call them totals.
Sen: Where are the counts?
$name: The scanner lists keep every seal. They never argue back.
NOTE
       ;;
    2) cat >> "$file" <<NOTE
Sen: Did you move a cart?
$name: Yes. I also moved one when nobody was watching.
Sen: Why?
$name: A queue is not an audience.
Sen: How do you get on with stock counts?
$name: We disagree about wheels. I say they are not inventory.
Sen: Where are movements recorded?
$name: Dispatch and the gate each keep a copy of their business.
NOTE
       ;;
    3) cat >> "$file" <<NOTE
Sen: Did you arrange loans?
$name: Several. I took a cart without asking the returns desk.
Sen: Was the desk upset?
$name: The desk prefers notice. I prefer getting things done.
Sen: Did you use a pass?
$name: Yes. The office has the details.
Sen: And the permits?
$name: They have dates and seals. Temporary means a date, ideally.
NOTE
       ;;
    4) cat >> "$file" <<NOTE
Sen: Were you at the gate?
$name: Yes. I left my desk and took a cart.
Sen: Did anyone know?
$name: Cart movements saw me. We are not speaking about the trolley.
Sen: What is wrong with the trolley?
$name: Its wheels have opinions. I have stronger ones.
Sen: Where are the returns?
$name: The scanner lists them. Forms return more reliably than equipment.
NOTE
       ;;
  esac
done
cat > "$case_dir/interviews/05.txt" <<'NOTE'
Tomi Bell — gate clerk
Sen: What does a gate pass prove?
Tomi Bell: A badge and code were confirmed for that movement.
Sen: And the crate?
Tomi Bell: The permit has a seal. I do not have X-ray eyes.
Sen: Do you like the paperwork?
Tomi Bell: It is less noisy than the festival director.
Sen: Are the gate records complete?
Tomi Bell: For these two days, yes. Even the boring trips.
NOTE
chown -R learner:learner "$case_dir"
find "$case_dir" -type f -exec chown root:root {} + -exec chmod 0644 {} +
(cd "$case_dir" && find . -type f -print | sort | xargs sha256sum) > "$manifest_dir/manifest"
chmod 0700 "$manifest_dir"
