# 05: `/whats-next` reports how many traces are broken

**What to build:** `skills/whats-next/facts.sh` gains `broken_traces=<n>|none`, the count of `lib/trace-check.sh` findings in a conformed repo (`none` when not conformed or when there are none). The `whats-next` skill shows a non-zero count as a note beside its recommendation, and recommends fixing the traces only when nothing is claimed and the frontier is empty. The `tbd_implemented` fact and its decision-table row are removed: the trace check's direction 2 covers them.

**Blocked by:** 02

**Status:** resolved

- [x] `broken_traces` is the finding count in a repo with broken traces, `none` in a clean conformed repo and in an unconformed one (`tests/whats-next-facts.test.sh`, `traces:` cases)
- [x] A trace-check error shows as an error value, not as `none` (same test)
- [x] `tbd_implemented` is gone from `facts.sh`, its header comment, the skill's decision table and `tests/whats-next-facts.test.sh`; an `implemented` `test: TBD` requirement is counted in `broken_traces` instead (same test)
- [x] The skill's decision table: a non-zero count is a note beside the recommendation; it is the recommendation only when `claimed` and `frontier` are both `none` (manual: read the text; trial by hand on a scratch repo with one broken trace, once with an open ticket and once without)
- [x] `bash tests/whats-next-facts.test.sh` passes

## Trial notes

- The `whats-next` table is a prompt, and the installed plugin is an older copy without this change, so its `SKILL.md` was followed by hand from the repo root: in a scratch repo with one broken trace (a Verification naming a test name that isn't in the file), `facts.sh` printed `broken_traces=1`. With a `ready-for-agent` ticket open, walking the table gave row 14 (`/clear`, then `/implement .scratch/f/issues/01-t.md`) with the `Note:` line. With the ticket resolved (`claimed` and `frontier` both `none`), row 15 won: fix the broken traces.
- The error value is `error (<first stderr line of the trace check>)`; the skill shows it only as a note, never as a recommendation.
- Removing row 11 (`tbd_implemented`) and inserting the traces row after the frontier row kept rows 16–21 at their numbers; the frontier row is now 14.
