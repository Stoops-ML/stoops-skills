# 03: Drift check suite: shared fixtures and parallel cases

**What to build:** The drift check suite (`tests/drift-check.test.sh`, 212 s and 197 cases in the 2026-12-13 serial baseline) runs much faster, with the same checks. Cases that start from the same repo state share a fixture built once per run and copied into each case's own directory. Cases run in parallel, at most one per CPU, and print in case order, so the output reads as it did serially. `SERIAL=1` runs cases one at a time, for debugging. Case names, case-name filters and the summary line keep their form. The `smoke:` cases keep their names and still run under the filter the pre-commit hook uses. Only the suite changes, never the drift check hook. See `.scratch/test-speed/spec.md` (user stories 23, 26–33, 36, 37).

**Blocked by:** 02 (Selective run with `--since <ref>`)

**Status:** resolved

- [x] Its time before the rewrite is measured on the dev laptop with `bash tests/drift-check.test.sh` and recorded in the notes
- [x] Cases that start from the same repo state share one fixture built per run and copied per case. Each case still works in its own directory, so no case sees another's changes
- [x] Cases run as background jobs, at most as many at once as the machine has CPUs. Each case's output is buffered and printed in case order
- [x] `SERIAL=1` runs cases one at a time
- [x] Every case name from before the rewrite still appears and passes, both in parallel and with `SERIAL=1`. The summary line still counts 197 cases (list the names before and after and diff them)
- [x] Existing case-name filters still select the same cases. `bash tests/drift-check.test.sh smoke:` runs the same smoke cases, and the pre-commit hook still runs them
- [x] Deliberate break: with the drift check hook temporarily changed to allow every commit, the cases that expect a deny fail. The hook is restored afterwards, and the ticket records which cases failed
- [x] One new case checks an input the old suite didn't cover (for example, a case whose fixture copy lacks a file the shared fixture has), per the workflow doc's rule for refactor tickets
- [x] The drift check hook doesn't change. If profiling shows it is the bottleneck, open a separate ticket
- [x] The suite's `# Covers:` header is still accurate
- [x] The suite's line in the workflow doc gives its time before and after the rewrite
- [x] `bash tests/all.sh` passes

## Notes

- **Times (2026-12-13, this laptop, `bash tests/drift-check.test.sh` on its own).** Before: 179 s (197 passed). The suite already ran in 16 round-robin shards, so the 212 s serial baseline in the spec had already dropped. After: 128 s (198 passed). `-j 8` took 167 s, so the default stays one worker per CPU. `SERIAL=1`: 467 s, 198 passed. In the full side-by-side run it took 230 s, against 218 s before. The suites compete for process starts, so its gain there is small.
- **Where the time goes.** The harness costs about 240 ms per case (repo copy, two perl calls, git add). Most of each case is the hook's own git and perl process starts. The hook stays unchanged, per the ticket. A faster hook would need its own ticket with a requirements-first step; none is opened, since the suite meets its job and the full run is under budget.
- **Fixtures.** `case_start "<name>" [fixture]` copies one of four fixtures built once per run: `seed`, `adopted`, `restored` and `traced`. The last three replace the setup lines at 67, 10 and 14 case sites in the source (the new case is a 68th `adopted` site); sites inside the per-tool and per-command loops run more than once. Each case still works in its own copy, `repo-<n>`. The seed drops git's sample hooks, so each copy has fewer files.
- **Parallel cases.** The parent starts one worker per CPU. Each worker is a copy of the script and claims the next unclaimed case with a noclobber create, which is atomic, so at most N cases run at once and a slow case doesn't hold up a fixed shard. Each case's output goes to its own file. The parent prints the files in case order with builtin reads, since a `cat` per case would cost a process start each. A case whose worker died prints `FAIL - <name> (did not finish)`. A process per case was ruled out: it would add a bash start to every case.
- **Names.** Sorted names before and after differ only by the new case, so 197 old names plus 1 new one gives 198. The parallel and `SERIAL=1` runs print the cases in the same order. `smoke:` selects the same 18 cases. The pre-commit hook runs them as before (12 s).
- **Deliberate break.** With `exit 0` inserted as line 2 of `hooks/drift-check.sh`, 132 cases failed and 66 passed. Every case that expects a deny failed, the new fixture case included. The 66 that passed expect an allow, or check `hooks.json` or that no git hook is installed. The hook was restored with `git checkout`.
- **New case.** `fixture: a copy lacking a tracked file the fixture has still names only the staged source file`. It deletes `seed.txt` from an `adopted` copy without staging the delete. The deny message must still name only `src/app.ts`.
- **Full run.** `bash tests/all.sh`: all 10 suites passed in 286 s. `drift-check.test.sh`: 198 passed, 0 failed.
- **Review fixes.** These come from the Standards and Spec review:
  - The new case no longer checks that the shared fixture keeps `seed.txt`. That check was on the harness, not the hook (CODING_STANDARDS.md, drift check rule 4), and it couldn't fail, since each case works on a `cp -r` copy.
  - `print_file` and `print_summary` now hold the builtin-read printing and the summary lines. The worker path and the serial path share them.
  - `MODE` is `parent` or `worker`. The value `serial` was wrong when the parent runs workers.
  - The fixture-site counts above are corrected.
  - Left as is: dropping the sample hooks from the seed. It is a fixture change for speed, and no case runs a sample hook. Also left: N workers claiming cases rather than one background job per case (see "Parallel cases" above; the cap and the order hold). Also left: a case no worker ever claimed (every worker crashed) prints `case <n>` rather than its name, because only a claim records the name.
- **After the review fixes.** `bash tests/all.sh --since 30efb37` passed: drift check 198 passed in 131 s, plus req-check and syntax-check. The run took 132 s and printed the over-budget warning (120 s for a selective run). A selective run that selects this suite still exceeds that budget: the spec's note that the 2-minute budget "depends on the drift check not being selected, or on its rewrite" is only partly met, since the rest of the time is the hook's own process starts.
