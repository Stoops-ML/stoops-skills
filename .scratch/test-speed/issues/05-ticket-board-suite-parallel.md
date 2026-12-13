# 05: Ticket board suite: shared fixtures and parallel cases

**What to build:** The ticket board suite (`tests/ticket-board.test.sh`, 43 s and 77 cases in the 2026-12-13 serial baseline) runs much faster, with the same checks. Cases that start from the same repo state share a fixture built once per run and copied into each case's own directory. Cases run in parallel, at most one per CPU, and print in case order, so the output reads as it did serially. `SERIAL=1` runs cases one at a time, for debugging. Case names, section filters and the summary line keep their form. Only the suite changes, never the board script. See `.scratch/test-speed/spec.md` (user stories 25, 26–32, 36, 37).

**Blocked by:** 02 (Selective run with `--since <ref>`)

**Status:** resolved

- [x] Its time before the rewrite is measured on the dev laptop with `bash tests/ticket-board.test.sh` and recorded in the notes
- [x] Cases that start from the same repo state share one fixture built per run and copied per case. Each case still works in its own directory, so no case sees another's changes
- [x] Cases run as background jobs, at most as many at once as the machine has CPUs. Each case's output is buffered and printed in case order
- [x] `SERIAL=1` runs cases one at a time
- [x] Every case name from before the rewrite still appears and passes, both in parallel and with `SERIAL=1`. The summary line still counts 77 cases (list the names before and after and diff them)
- [x] Existing section filters (`blocked`, `html`, `readme` and the rest) still select the same cases
- [x] Deliberate break: with the board script temporarily changed to drop the blocked marker, the cases that check blocked tickets fail. The script is restored afterwards, and the ticket records which cases failed
- [x] One new case checks an input the old suite didn't cover (for example, a case whose fixture copy lacks a file the shared fixture has), per the workflow doc's rule for refactor tickets
- [x] The board script doesn't change. If profiling shows it is the bottleneck, open a separate ticket
- [x] The suite's `# Covers:` header is still accurate
- [x] The suite's line in the workflow doc gives its time before and after the rewrite
- [x] `bash tests/all.sh` passes

## Notes

- **Times (2026-12-13, this laptop, `bash tests/ticket-board.test.sh` on its own).** Before: 41 s (77 passed). After: 25 s (78 passed). `SERIAL=1`: 52 s, 78 passed. With `-j 4` it took 20 s and with `-j 8` 24 s, so on Windows more than about 4 jobs at once gains nothing. Process starts are the limit, and most of them come from the board script itself, run 78 times. The ticket asks for at most one job per CPU, so the default stays `nproc`. No separate ticket is opened for the board script, since the suite is now well inside the budgets (as in ticket 04).
- **Fixture.** Every repo in the old suite started from a bare `git init` with `core.autocrlf false`, so there is one fixture: that empty repo, built once per run without git's sample hooks. `new_repo` copies it.
- **Parallel cases.** The states on one repo are still built in order. Each case copies the repo as it stands into its own directory, `case-<n>`, and runs its check there in a background subshell. The subshell keeps the board arguments (`args`) that were set when the case was queued. The output goes to its own files. A counter and `wait -n` keep at most N jobs running (`-j N`, default `nproc`, as in `whats-next-facts.test.sh`). Once all are done, the parent prints each case's stderr and then its output, in case order, with builtin reads. A case whose first line isn't `ok` fails the run. `SERIAL=1` (or `-j 1`) runs each case in the foreground and prints as it goes. The checks (`has`, `lacks`, `order`, `exact`, `first_line`, `same_frontier`, `data`) keep their names and arguments. Each one queues a `c_*` function holding its old body. The inline cases (`notes`, `kinds`, `html`, `align`, `read-only`, `readme`) moved into `c_*` functions unchanged.
- **Order dependence removed.** Three old cases read a page that an earlier case had written: `html: the page shows when it was generated`, `html: the page names no external resource` and `html: the data holds no raw <, > or &`. Filtered on their own, the old suite failed the first (checked). The `html` and `html-chars` sections now run `board.sh --html` at state level, after the `data` cases (so a `data` case can't pass on a page left over from an earlier run). The cases read the page that run wrote in their own copy. Filtered on their own, all three now pass.
- **Names.** The parallel and `SERIAL=1` runs print the same lines in the same order (diffed). Sorted names before and after differ only by the new case, so 77 old names plus 1 new one gives 78. The summary line keeps its form (`all passed (N cases)`). Each section filter (all 15) and two name-prefix filters (`blocked: names`, `kinds: a`) select the same cases as before. The one exception is `html`, which adds the new case. A filter matching no case still prints `no case matches any of: …` and exits 1.
- **Deliberate break.** With line 145 of `board.sh` changed to `marker=""` for a blocked ticket, these 4 cases failed and the other 74 passed: `blocked: names every open blocker`, `blocked: a resolved blocker no longer blocks`, `frontier: a blocked ticket is not marked`, `readme: the sample board matches the board's output`. The two `blocked:` cases that expect `[free]` rightly still pass. The script was restored with `git checkout`.
- **New case.** `html: a page directory without its .gitignore gets it back`. The repo's state holds the page and its `.gitignore` from the state-level `--html` run. The case's copy deletes the `.gitignore`, checks that git then sees the page directory as untracked, runs `--html`, and expects the `.gitignore` back and a clean tree. The old suite only covered a page directory that the board created from nothing. The next case's copy still has the `.gitignore`, because the delete happened only in this case's own copy.
- `board.sh` is unchanged. The `# Covers:` header is unchanged and still accurate, since the suite runs the same scripts (`board.sh`, `facts.sh` and what they source, plus `README.md` for the `readme` case).
- **Full run.** `bash tests/all.sh`: all 10 suites passed in 304 s, just over the 300 s budget, so the `WARNING:` line printed (the workflow doc already gives 280–322 s for a full run). `ticket-board.test.sh`: 78 cases in 151 s side by side, since the suites compete for process starts. `drift-check.test.sh`: 198 passed, 0 failed.
- **Review fixes.** These come from the Standards and Spec review. Neither axis found a hard violation or a missing requirement.
  - `lacks` now fails when the board prints nothing, and `html: an unknown feature writes no page` now checks for the unknown-feature message. Both were negative checks that passed on empty output, against Tests rule 1 of `CODING_STANDARDS.md`.
  - `queue` now counts the case itself, and `want` only answers whether a case runs. The `queue` comment explains the `c_*` bodies.
  - The workflow doc line says where its times come from (a run of the suite on its own, not `--serial`). It no longer gives a case count.
  - Left as is:
    - `queue`/`report` near-copied across the three rewritten suites. Each ticket asked for its suite alone, so pulling them into a shared helper is its own change.
    - `-j N`, as in ticket 04.
    - A case's stderr printing in one block before its result line.
    - The reviewer not re-running the deliberate break (it may not edit `board.sh`). The run above stands.
- **After the review fixes.** Parallel and `SERIAL=1` runs: 78 passed each, with the same output and the same names as before the fixes. `bash tests/all.sh --since f47a9cc` passed in 31 s: ticket-board, req-check and syntax-check.
