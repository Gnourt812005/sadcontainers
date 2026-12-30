# quiet-yard: an item missing from the festival store

**Level:** Easy · **Time:** 30m · **Tags:** mystery, investigation, files

The festival's portable moon is missing. It folds into a crate. The real one
does not, according to the supplier.

Inspector Leila Sen has left everything she collected in
`/home/learner/cases/quiet-yard/`. Begin with `note.txt`.

**Task:** find who drove the moon out of the yard, and in which van. Leave the
case records unchanged; scratch files are fine.

Write `/home/learner/verdict.txt` with these two lines, exactly as recorded:

```text
culprit: FULL NAME
van: NUMBER PLATE
```

Be sure before you run `check`: after two wrong accusations the case is closed,
and you start again with new records.

Stuck? There is one hint per step, 01 to 06:
`base64 -d /home/learner/cases/quiet-yard/hints/01.b64`

Check: `make lab-check NAME=quiet-yard` (from the repo root, on your host).
