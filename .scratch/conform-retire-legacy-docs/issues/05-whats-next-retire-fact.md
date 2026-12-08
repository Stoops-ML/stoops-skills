# 05: `/whats-next` recommends finishing the retire step

Status: resolved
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
- The new `whats-next-facts.test.sh` cases (`conform_retire:`) put a bare `State:` line in another section: under `## Open items` in the no-section case, and under an `## ADRs` section placed before `## Legacy requirements docs` in the others. A `State: reviewed` case checks that an unknown value prints `none`. Mutation check after review: with the section scoping removed from `facts.sh`, five of the seven cases fail.
- The decision table's new rule is row 6, just after `conformed=no`; the rows after it are renumbered, along with the notes that cite them (now rows 15, 19 and 20). A new Row 6 note points to conform's "When to offer" (step 9).
- Known edge, as the spec words it: row 6 needs `conform_partial=no`, which a leftover pending block in `.drift-ignore` also turns to `yes`, while conform's own offer checks only `progress.md`. In that case `/whats-next` recommends row 2 (`/conform` resume) instead, which still leads to the offer. The table is a prompt, checked by reading it, not by a trial.
- Full suite (`bash tests/all.sh`) passes; `drift-check.test.sh` 168 passed, 0 failed.
