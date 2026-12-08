# 05: `/whats-next` recommends finishing the retire step

Status: ready-for-agent
Blocked by: 01

## What to build

`/whats-next` notices a conformed repo whose last step, retiring legacy requirements docs, isn't done. Its facts script gains `conform_retire=pending|drafted|kept|none`, read from the `State:` line of `## Legacy requirements docs` in `progress.md`. The value is `none` when the file or the section is missing.

Its decision table gains a rule placed just after "the repo isn't conformed". When every Area is reviewed (`conform_partial=no`) and `conform_retire` is `pending` or `drafted`, it recommends `/conform`, started by the user. `kept` and `none` recommend nothing.

## Acceptance criteria

- [ ] The facts script prints `conform_retire`. `whats-next-facts.test.sh` covers `pending`, `drafted`, `kept`, a missing section, a missing `progress.md`, and a CRLF `progress.md`, and passes.
- [ ] The `whats-next` decision table has the rule in the stated position, and it recommends `/conform` only for `pending` or `drafted` with `conform_partial=no`. Manual (the table is a prompt).
- [ ] The facts script's header comment documents the new fact, as it does the existing ones.
