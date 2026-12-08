# 05: `/whats-next` recommends finishing the retire step

Status: ready-for-agent
Blocked by: 01

## What to build

`/whats-next` notices a conformed repo whose last step, retiring legacy requirements docs, isn't done. Its facts script gains `conform_retire=pending|drafted|kept|none`, read from the `State:` line of `## Legacy requirements docs` in `progress.md`. The value is `none` when the file or the section is missing.

Its decision table gains a rule placed just after "the repo isn't conformed". When every Area is reviewed (`conform_partial=no`) and `conform_retire` is `pending` or `drafted`, it recommends `/conform`, started by the user. `kept` and `none` recommend nothing.

## Acceptance criteria

- [x] The facts script prints `conform_retire`. `whats-next-facts.test.sh` covers `pending`, `drafted`, `kept`, a missing section, a missing `progress.md`, and a CRLF `progress.md`, and passes.
- [x] The `whats-next` decision table has the rule in the stated position, and it recommends `/conform` only for `pending` or `drafted` with `conform_partial=no`. Manual (the table is a prompt).
- [x] The facts script's header comment documents the new fact, as it does the existing ones.

## Notes

- `facts.sh` prints `conform_retire` right after `conform_partial`. Only `pending`, `drafted` and `kept` are passed through; any other value, a missing section or a missing `progress.md` prints `none`. A retired repo has no `progress.md` (the retire step removes it), so it reads as `none`.
- The new `whats-next-facts.test.sh` cases (`conform_retire:`) put the section between two others, with a `State:` line in the following `## ADRs` section and a `- State:` line under `## Open items` in the no-section case, so a `State:` outside the section isn't read.
- The decision table's new rule is row 6, just after `conformed=no`; the rows after it are renumbered, along with the notes that cite them (now rows 15, 19 and 20). A new Row 6 note says the user types `/conform` and that `kept` and `none` match nothing. The table is a prompt, checked by reading it, not by a trial.
- Full suite (`bash tests/all.sh`) passes; `drift-check.test.sh` 168 passed, 0 failed.
