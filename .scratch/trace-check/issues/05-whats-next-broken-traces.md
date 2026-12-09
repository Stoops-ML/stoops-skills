# 05: `/whats-next` reports how many traces are broken

**What to build:** `skills/whats-next/facts.sh` gains `broken_traces=<n>|none`, the count of `lib/trace-check.sh` findings in a conformed repo (`none` when not conformed or when there are none). The `whats-next` skill shows a non-zero count as a note beside its recommendation, and recommends fixing the traces only when nothing is claimed and the frontier is empty. The `tbd_implemented` fact and its decision-table row are removed: the trace check's direction 2 covers them.

**Blocked by:** 02

**Status:** ready-for-agent

- [ ] `broken_traces` is the finding count in a repo with broken traces, `none` in a clean conformed repo and in an unconformed one (`tests/whats-next-facts.test.sh`, `traces:` cases)
- [ ] A trace-check error shows as an error value, not as `none` (same test)
- [ ] `tbd_implemented` is gone from `facts.sh`, its header comment, the skill's decision table and `tests/whats-next-facts.test.sh`; an `implemented` `test: TBD` requirement is counted in `broken_traces` instead (same test)
- [ ] The skill's decision table: a non-zero count is a note beside the recommendation; it is the recommendation only when `claimed` and `frontier` are both `none` (manual: read the text; trial by hand on a scratch repo with one broken trace, once with an open ticket and once without)
- [ ] `bash tests/whats-next-facts.test.sh` passes
