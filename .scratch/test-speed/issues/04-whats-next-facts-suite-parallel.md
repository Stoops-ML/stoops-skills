# 04: Whats-next facts suite: shared fixtures and parallel cases

**What to build:** The whats-next facts suite (`tests/whats-next-facts.test.sh`, 129 s in the 2026-12-13 serial baseline) runs much faster, with the same checks. Working on one fact no longer takes minutes. Cases that start from the same repo state share a fixture built once per run and copied into each case's own directory. Cases run in parallel, at most one per CPU, and print in case order, so the output reads as it did serially. `SERIAL=1` runs cases one at a time, for debugging. Case names, case-name filters and the summary line keep their form. Only the suite changes, never `facts.sh` or `lib/tickets.sh`. See `.scratch/test-speed/spec.md` (user stories 24, 26–32, 36, 37).

**Blocked by:** 02 (Selective run with `--since <ref>`)

**Status:** ready-for-agent

- [ ] Its time before the rewrite is measured on the dev laptop with `bash tests/whats-next-facts.test.sh` and recorded in the notes
- [ ] Cases that start from the same repo state share one fixture built per run and copied per case. Each case still works in its own directory, so no case sees another's changes
- [ ] Cases run as background jobs, at most as many at once as the machine has CPUs. Each case's output is buffered and printed in case order
- [ ] `SERIAL=1` runs cases one at a time
- [ ] Every case name from before the rewrite still appears and passes, both in parallel and with `SERIAL=1`. The case count in the summary line is unchanged (list the names before and after and diff them)
- [ ] Existing case-name prefix filters (for example `frontier:`) still select the same cases
- [ ] Deliberate break: with `facts.sh` temporarily changed so that one fact always reports the wrong value, the cases for that fact fail. The script is restored afterwards, and the ticket records which cases failed
- [ ] One new case checks an input the old suite didn't cover (for example, a case whose fixture copy lacks a file the shared fixture has), per the workflow doc's rule for refactor tickets
- [ ] `facts.sh` and `lib/tickets.sh` don't change. If profiling shows either is the bottleneck, open a separate ticket
- [ ] The suite's `# Covers:` header is still accurate
- [ ] The suite's line in the workflow doc gives its time before and after the rewrite
- [ ] `bash tests/all.sh` passes
