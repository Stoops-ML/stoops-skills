# 01: Runner runs suites side by side

**What to build:** `bash tests/all.sh` runs every suite side by side by default, so a full run takes about as long as its slowest suite (about 3.5 minutes, set by the drift check suite, against 491 s serial today). `--serial` keeps today's one-at-a-time run for measuring each suite's own time. The output reads the same either way: a progress line as each suite ends, then a summary in a fixed order, then the FAIL lines. A run over its budget prints a warning but doesn't fail. See `.scratch/test-speed/spec.md` (user stories 1, 3, 4, 7, 18–22, 35).

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] With no arguments, the runner runs every suite side by side. Each suite's output goes to its own file, so suites never interleave
- [x] `--serial` runs one suite at a time, as today
- [x] The runner prints the suites it is running, then a progress line as each suite ends
- [x] The summary lists suites in alphabetical order with each one's result, time and last line, in parallel and serial runs alike. Each failing suite's FAIL lines follow the summary
- [x] The exit code is non-zero when any suite fails
- [x] Budgets live in the runner: 300 s for a full run and 120 s for a selective run (used by ticket 02). A run over its budget prints a warning line after the summary and keeps its exit code. An environment variable can lower the budgets, for tests
- [x] A new runner suite tests the runner at its command line. Each case copies the runner into a throwaway repo's tests directory next to stub suites, and each stub records that it ran and sleeps or exits as the case sets. Cases cover: the fixed summary order; parallel total time near the slowest stub's and serial total time near the sum; a failing stub's exit code, with its FAIL lines after the summary; the over-budget warning, with lowered budgets
- [x] If the ticket performance suite proves timing-sensitive under load, it runs serially and this ticket notes why
- [x] The workflow doc's Tests section describes default parallel runs, `--serial`, the budgets, and each suite's time plus the full-run time measured after this change. It drops the "running the slow suites side by side skews their times" advice in favour of `--serial`
- [x] `bash tests/all.sh` passes

## Notes

- **Timing check by overlap, not wall-clock.** The criterion asks for "parallel total time near the slowest stub's and serial total time near the sum". A first version checked that (3 s stubs: under 8 s side by side, at least 9 s serial), and it failed inside the full run: beside the other suites the parallel case took 16 s. `tests/runner.test.sh` checks overlap instead. Side by side, each stub waits until all three have started, which a serial run can't allow. With `--serial`, each stub records how many others were running when it started, and every count must be 0. Each check was confirmed to fail on a runner that ran parallel jobs one at a time, and on one that ran `--serial` jobs side by side. Another mutation rotated the suite order, which the order checks caught, and dropping the warning or the exit code was caught as well.
- **Ticket performance suite.** It passed in both parallel full runs, so it runs side by side like the rest. It checks process counts, not times.
- **Measured times (2026-12-13, this laptop).** A full run takes 280 s side by side and 381 s with `--serial`, against 491 s for the serial baseline. Side by side is short of the spec's "about as long as its slowest suite" (drift check, 128 s on its own). The suites compete for process starts, which are slow on Windows, so each one runs about twice as slowly beside the others (drift check 218 s, whats-next facts 279 s). The run is under the 300 s budget, but only by 20 s. The rewrite tickets (03–05) are where the remaining gain is. `drift-check.test.sh`: 197 passed, 0 failed.
- **Budgets.** `ALL_BUDGET_FULL` and `ALL_BUDGET_SELECTIVE` override them. The selective budget is defined but unused until ticket 02 adds `--since`.
- **Review fixes.** Fixes from the Standards and Spec review:
  - The negative checks now prove their subject. The unknown-argument case also runs the runner normally and sees the stub run. The parallel case shows that a stub does see the others running, which `all_alone` depends on. The stub registers itself before counting the stubs that are running.
  - The runner kills its suite jobs on exit.
  - `LC_ALL=C` applies only to the glob, so suites keep the caller's locale.
  - The runner suite unsets the budget overrides.
  - The four fast suites have measured times in the workflow doc.
  - spec.md's test list describes the overlap check.
  - Left as is: the shared pass/FAIL format in `all.sh`'s progress and summary lines (two uses), and `git init` per case, which ticket 02's cases need.
- **Full run after the review fixes.** All 10 suites passed in 322 s, over the 300 s budget, against 280 s in the run before. The warning fired and the exit code stayed 0, as designed. Side-by-side runs on this laptop sit at the budget line until tickets 03–05 speed up the slow suites.
