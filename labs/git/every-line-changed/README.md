# every-line-changed: a noisy price review

**Level:** Medium · **Time:** 30m · **Tags:** git, files

In `~/pricelist`, your `feature/tax-rate` review shows every line of `catalog.csv` changed, although you only updated the tax rate for the standard plan.

**Task:**

- Publish `feature/tax-rate` on top of the original `main`, leaving origin `main` unchanged and local and origin `feature/tax-rate` at the same commit.
- In the review, `catalog.csv` must differ from `main` only in the standard plan line, with LF line endings in the stored catalog. No other project content may change.
- It must not happen again to anyone: in any fresh clone, a `catalog.csv` saved with CRLF is stored with LF. `tools/import.bat` runs on Windows and must still have CRLF when checked out.

Check: `make lab-check NAME=every-line-changed` (from the repo root, on your host).
