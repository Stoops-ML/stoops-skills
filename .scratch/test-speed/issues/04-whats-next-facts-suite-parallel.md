# 04: Whats-next facts suite: shared fixtures and parallel cases

**What to build:** The whats-next facts suite (`tests/whats-next-facts.test.sh`, 129 s in the 2026-12-13 serial baseline) runs much faster, with the same checks. Working on one fact no longer takes minutes. Cases that start from the same repo state share a fixture built once per run and copied into each case's own directory. Cases run in parallel, at most one per CPU, and print in case order, so the output reads as it did serially. `SERIAL=1` runs cases one at a time, for debugging. Case names, case-name filters and the summary line keep their form. Only the suite changes, never `facts.sh` or `lib/tickets.sh`. See `.scratch/test-speed/spec.md` (user stories 24, 26–32, 36, 37).

**Blocked by:** 02 (Selective run with `--since <ref>`)

**Status:** resolved

- [x] Its time before the rewrite is measured on the dev laptop with `bash tests/whats-next-facts.test.sh` and recorded in the notes
- [x] Cases that start from the same repo state share one fixture built per run and copied per case. Each case still works in its own directory, so no case sees another's changes
- [x] Cases run as background jobs, at most as many at once as the machine has CPUs. Each case's output is buffered and printed in case order
- [x] `SERIAL=1` runs cases one at a time
- [x] Every case name from before the rewrite still appears and passes, both in parallel and with `SERIAL=1`. The case count in the summary line is unchanged (list the names before and after and diff them)
- [x] Existing case-name prefix filters (for example `frontier:`) still select the same cases
- [x] Deliberate break: with `facts.sh` temporarily changed so that one fact always reports the wrong value, the cases for that fact fail. The script is restored afterwards, and the ticket records which cases failed
- [x] One new case checks an input the old suite didn't cover (for example, a case whose fixture copy lacks a file the shared fixture has), per the workflow doc's rule for refactor tickets
- [x] `facts.sh` and `lib/tickets.sh` don't change. If profiling shows either is the bottleneck, open a separate ticket
- [x] The suite's `# Covers:` header is still accurate
- [x] The suite's line in the workflow doc gives its time before and after the rewrite
- [x] `bash tests/all.sh` passes

## Notes

- **Times (2026-12-13, this laptop, `bash tests/whats-next-facts.test.sh` on its own).** Before: 85 s (61 passed). The 129 s serial baseline in the spec had already dropped. After: 33 s (62 passed). `SERIAL=1`: 79 s, 62 passed. Building every repo state and copy without running `facts.sh` (a filter matching no case) takes about 6 s. The rest is `facts.sh` itself, run 62 times, which stays unchanged, per the ticket. No separate ticket is opened, since the suite is now well inside the budgets.
- **Fixtures.** `new_repo <name> [--setup]` copies one of two fixtures built once per run (side by side): `bare` (one commit) and `setup` (one commit with the issue tracker doc and `CLAUDE.md`). They replace a `git init` and a commit per repo. The fixtures drop git's sample hooks, so each copy has fewer files, as in ticket 03.
- **Parallel cases.** The cases on one repo build on each other's state, so the states are still built in order. Each case (`expect` or `absent`) copies the repo as it stands into its own directory, `case-<n>`, and starts `facts.sh` on that copy as a background job. The job's output goes to its own files. While the job runs, the script goes on to build the next state. A counter and `wait -n` keep at most N jobs running (`-j N`, default `nproc`). Once all are done, the parent checks each case's output in case order with builtin reads and `[[ =~ ]]` (the same ERE as the old `grep -E`), with no process start per case. Each case's stderr is printed just before its result line. `SERIAL=1` (or `-j 1`) runs each case in the foreground and prints as it goes.
- **Names.** Sorted names before and after differ only by the new case, so 61 old names plus 1 new one gives 62. The summary line keeps its form (`all passed` / `FAILED`). The parallel and `SERIAL=1` runs print the same lines in the same order. `frontier:` selects the same 11 cases as before.
- **Deliberate break.** With line 131 of `facts.sh` changed to `echo "frontier=wrong"`, all 11 `frontier:` cases failed and the other 51 passed: `first open ticket`, `blocked ticket is not it`, `unblocked once blocker resolved`, `claimed ticket is not frontier`, `all resolved`, `ticket set with no spec or map`, `needs-triage is not frontier`, `needs-info is not frontier`, `ready-for-human is not frontier`, `no triage role counts`, `triaged conform issue`. The script was restored with `git checkout`.
- **New case.** `setup: tracker doc deleted from a setup copy`. It deletes the tracked `docs/agents/issue-tracker.md` from a `setup` copy without committing the delete, and expects `setup=no (missing: issue tracker doc)`. The old suite only covered a doc that was never there. The case runs just before `setup: CRLF and trailing space`, whose fresh `setup` copy still needs the doc. So a copy that shared files with the fixture would fail that case.
- `facts.sh` and `lib/tickets.sh` are unchanged. The `# Covers:` header is unchanged and still accurate, since the suite runs the same scripts.
- **Full run.** `bash tests/all.sh`: all 10 suites passed in 248 s. `whats-next-facts.test.sh`: 62 cases in 104 s side by side, since the suites compete for process starts. `drift-check.test.sh`: 198 passed, 0 failed.
- **Review fixes.** These come from the Standards and Spec review. Neither axis found a hard violation or a missing requirement.
  - `ARGS`/`arg` is now `WANTS`/`want`: the value regex for `expect`, the present key for `absent`. `seen` is now `present`.
  - `queue` runs `facts.sh` from one line. `SERIAL=1` waits for it straight away.
  - `report` reads the output once with `mapfile` and branches on the case kind once, not once per line.
  - Left as is: the parallel arrays (the bash idiom for a record per case); `-j` with no value aborting under `set -u`, as in `drift-check.test.sh`; stderr from the build steps printing before the deferred results; and the new case taking the same `facts.sh` path as `setup: tracker doc missing`. Its value is the isolation check on the copies, which is what the ticket's example asks for.
- **After the review fixes.** `bash tests/all.sh --since b650f53` passed in 30 s: whats-next facts (62 cases), req-check and syntax-check.
