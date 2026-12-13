# 05: Ticket board suite: shared fixtures and parallel cases

**What to build:** The ticket board suite (`tests/ticket-board.test.sh`, 43 s and 77 cases in the 2026-12-13 serial baseline) runs much faster, with the same checks. Cases that start from the same repo state share a fixture built once per run and copied into each case's own directory. Cases run in parallel, at most one per CPU, and print in case order, so the output reads as it did serially. `SERIAL=1` runs cases one at a time, for debugging. Case names, section filters and the summary line keep their form. Only the suite changes, never the board script. See `.scratch/test-speed/spec.md` (user stories 25, 26–32, 36, 37).

**Blocked by:** 02 (Selective run with `--since <ref>`)

**Status:** ready-for-agent

- [ ] Its time before the rewrite is measured on the dev laptop with `bash tests/ticket-board.test.sh` and recorded in the notes
- [ ] Cases that start from the same repo state share one fixture built per run and copied per case. Each case still works in its own directory, so no case sees another's changes
- [ ] Cases run as background jobs, at most as many at once as the machine has CPUs. Each case's output is buffered and printed in case order
- [ ] `SERIAL=1` runs cases one at a time
- [ ] Every case name from before the rewrite still appears and passes, both in parallel and with `SERIAL=1`. The summary line still counts 77 cases (list the names before and after and diff them)
- [ ] Existing section filters (`blocked`, `html`, `readme` and the rest) still select the same cases
- [ ] Deliberate break: with the board script temporarily changed to drop the blocked marker, the cases that check blocked tickets fail. The script is restored afterwards, and the ticket records which cases failed
- [ ] One new case checks an input the old suite didn't cover (for example, a case whose fixture copy lacks a file the shared fixture has), per the workflow doc's rule for refactor tickets
- [ ] The board script doesn't change. If profiling shows it is the bottleneck, open a separate ticket
- [ ] The suite's `# Covers:` header is still accurate
- [ ] The suite's line in the workflow doc gives its time before and after the rewrite
- [ ] `bash tests/all.sh` passes
