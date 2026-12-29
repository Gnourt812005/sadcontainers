#!/usr/bin/env bash
# SPOILER: builds the folder with one edited copy. Runs as root inside the lab via stdin.
set -euo pipefail

dir=/srv/letters
rm -rf "$dir"; mkdir -p "$dir"
rm -f /home/learner/answer.txt

# The added word is picked per boot so it cannot be memorised. None of these
# words appear in the template, so the edit always adds exactly one new word.
words=(ledger marigold quorum tangerine velvet kestrel bramble lantern cobalt sparrow
       meadow pewter saffron thimble ember harbor juniper)
word=${words[RANDOM % ${#words[@]}]}

template=$(cat <<'T'
Dear team,
Please keep the spare key in the drawer by the front desk.
Sign the sheet before you take the van keys out.
Keep the side door closed after six in the evening.
The printer on the second floor needs toner by Friday.
Put empty boxes back in the store when you are finished.
Lunch orders close at half past eleven each day.
Thank you for keeping the shared drive tidy.
T
)

odd=$(( RANDOM % 12 + 1 ))
for i in $(seq 1 12); do
  f=$(printf '%s/letter-%02d.txt' "$dir" "$i")
  if (( i == odd )); then
    # The one real edit: a single word added on line 2.
    printf '%s\n' "$template" | sed "s/in the drawer/in the $word drawer/" > "$f"
  elif (( i % 4 == 0 )); then
    # Decoys: same text, saved with Windows line endings (CRLF). md5sum sees
    # them as different files, so they look like extra odd copies.
    printf '%s\n' "$template" | sed 's/$/\r/' > "$f"
  else
    printf '%s\n' "$template" > "$f"
  fi
done
chmod 755 "$dir"
chmod 644 "$dir"/*.txt
