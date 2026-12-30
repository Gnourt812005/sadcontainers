# quiet-yard: an item missing from the festival store

**Level:** Easy · **Time:** 20m · **Tags:** mystery, investigation, files

The festival's portable moon is missing. It folds into a crate. The real one
does not, according to the supplier.

Inspector Leila Sen has left the yard's records at
`/home/learner/cases/quiet-yard/`. Begin with `yard/shift.txt`.

**Task:** identify who removed the missing crate from the yard without a
permit covering it. Leave the case records unchanged.

Write `/home/learner/verdict.txt` with exactly these three lines, replacing
the capitalised descriptions with values from the records:

```text
culprit: FULL NAME
missing_seal: SEAL IDENTIFIER
exit_pass: PASS IDENTIFIER
```

Use the full name and identifiers exactly as recorded.

Optional hints are numbered from 01 to 04. Open one with
`base64 -d /home/learner/cases/quiet-yard/hints/01.b64`, changing the number
when you want a later hint.

Check: `make lab-check NAME=quiet-yard` (from the repo root, on your host).
