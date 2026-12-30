# paper-tide: a market desk sending everyone to the same place

**Level:** Medium · **Time:** 35m · **Tags:** mystery, investigation, records

The market's queue-ticket printer has sent everyone to counter zero.
The market has counters one to twelve.

Inspector Leila Sen has collected the records at
`/home/learner/cases/paper-tide/`. Begin with `incident.txt`.

**Task:** identify who made the unauthorized production change that caused
the bad tickets. Leave the case records unchanged.

Write `/home/learner/verdict.txt` with these three keys and their values
from the records:

```text
culprit: FULL NAME
apply_trace: TRACE IDENTIFIER
badge: BADGE IDENTIFIER
```

Use the full name and identifiers exactly as recorded.

Stuck? There is one hint per step, 01 to 06:
`base64 -d /home/learner/cases/paper-tide/hints/01.b64`.

Check: `make lab-check NAME=paper-tide` (from the repo root, on your host).
