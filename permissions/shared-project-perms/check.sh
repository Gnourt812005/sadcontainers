#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
# We test the end result as each member: create, edit, delete. Nothing is fixed here.
d=/srv/team-atlas
fail() { echo "$1"; exit 1; }
# runuser -l gives a real login shell, so each member's ~/.profile (umask) applies.
# </dev/null: the script itself arrives on stdin, so keep the children off it.
as() { local u=$1; shift; runuser -l "$u" -c "$*" </dev/null; }
trap 'rm -f -- "$d"/chk-* 2>/dev/null' EXIT

[[ -d $d ]] || fail "$d does not exist"
[[ $(stat -c %U:%G "$d") == root:atlas ]] || fail "$d is not owned by root:atlas any more"

# One round: creator makes a file, editor (another member) appends to it,
# third member must not be able to delete it.
round() {
  local creator=$1 editor=$2 remover=$3
  local f="$d/chk-$RANDOM$RANDOM.txt"
  as "$creator" "echo made-by-$creator > $f" || fail "$creator cannot create a file in $d"

  local g mode
  g=$(stat -c %G "$f"); mode=$(stat -c %A "$f")
  [[ $g == atlas ]] || fail "a file $creator created belongs to group '$g', not atlas"
  [[ ${mode:5:1} == w ]] || fail "a file $creator created is not group-writable ($mode)"

  as "$editor" "echo edited-by-$editor >> $f" || fail "$editor cannot edit a file $creator created"

  if as "$remover" "rm -f -- $f" 2>/dev/null; then fail "$remover could delete a file $creator created"; fi
  [[ -e $f ]] || fail "a file $creator created was deleted"
}

round mara tomas ines
round tomas ines mara
echo "shared folder works for all three members"
