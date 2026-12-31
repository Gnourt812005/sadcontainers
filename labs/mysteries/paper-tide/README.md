# paper-tide: a market sending everyone to the same place

**Level:** Medium · **Time:** 45m · **Tags:** mystery, investigation, records

The market has ten ticket kiosks and twelve counters. This morning one kiosk
began sending everybody to counter zero. The queue has become a circle.

Inspector Leila Sen has left everything she collected in
`/home/learner/cases/paper-tide/`. Begin with `note.txt`.

**Task:** find who changed the kiosk, and the exact time the change was saved.
Leave the case records unchanged; scratch files are fine.

Write `/home/learner/verdict.txt` with these two lines, exactly as recorded:

```text
culprit: FULL NAME
changed_at: HH:MM:SS
```

Be sure before you run `check`: after two wrong accusations the case is closed,
and you start again with new records.

Stuck? There is one hint per step, 01 to 07:
`base64 -d /home/learner/cases/paper-tide/hints/01.b64`

Check: `make lab-check NAME=paper-tide` (from the repo root, on your host).
