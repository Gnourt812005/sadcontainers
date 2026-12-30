# late-window: a refund the closing desk cannot explain

**Level:** Hard · **Time:** 60m · **Tags:** mystery, investigation, http

The festival windbreaks are coming back. Their deposits are going out.
The closing desk thinks one refund has only completed the second part.

Inspector Leila Sen has left the case at
`/home/learner/cases/late-window/`. Begin with `cash-close.txt`.
The archive service is available inside this container.

**Task:** identify who released the unsupported refund in the stated
settlement window. Leave the case records unchanged.

Write `/home/learner/verdict.txt` with these three keys, replacing the
capitalised descriptions with values from the records:

```text
culprit: FULL NAME
refund: REFUND IDENTIFIER
audit_event: EVENT IDENTIFIER
```

Use the full name and identifiers exactly as recorded. Key order does not
matter. Scratch files may stay anywhere in the case directory.

Optional hints are numbered from 01 to 04. Open one with
`base64 -d /home/learner/cases/late-window/hints/01.b64`, changing the number
when you want a later hint. The interviews are optional too.

Check: `make lab-check NAME=late-window` (from the repo root, on your host).
