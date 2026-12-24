# 05: Many changes at once share a rewrite, and the last one always lands

**What to build:** A burst of ticket changes, such as `/to-tickets` writing eight files or several subagents working at once, costs a few rewrites instead of one each, and the page always ends on the latest state. One rewrite runs at a time per repo. A run that finds one going leaves it to finish; the one that is writing checks again afterwards and rewrites if something changed meanwhile. A crashed or hung rewrite never stops later ones. See the spec's "One rewrite at a time per repo" and "A crashed rewrite can't block later ones".

**Blocked by:** 04 (the hook)

**Status:** resolved

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] Ten runs started together after ten changes end with all ten on the page, and with far fewer than ten rewrites; the test counts them and states its limit (the hook's suite)
- [x] A change made while a rewrite is going, whose own run has already stopped, still reaches the page with no further event (same)
- [x] Changes that keep arriving can't keep one run going for ever: it has a stated limit, and the next event carries on (same)
- [x] A claim left by a run that was killed is taken over once it has expired, and two runs that find it expired don't both take it (same)
- [x] A rewrite that hangs is given up on after a stated time, nothing it started is left running, and the next check rewrites (same, with a board script that sleeps)
- [x] The expiry is longer than the time allowed for a hung rewrite, so a slow but live run isn't taken over
- [x] Two worktrees of one repo rewrite independently (same)
- [x] A run of `--html` by hand during a rewrite neither waits nor fails, and the page ends on the latest state (same)
- [x] It still prints nothing and exits 0 in every case above, and leaves no working files behind once the runs end, a killed run's aside (same)
- [x] The process-count bounds from ticket 04 hold, or are raised by a fixed number with the reason in the comments
- [x] `bash tests/all.sh --since <base>` passes

## Comments

- **The claim is a lock, not a file with an expiry.** A run holds a `flock` on `.scratch/.status/.gitignore`, which is always beside the page, while the board script runs. The system drops it when the run ends, however it ends. So a killed run's claim expires at once, only one of two runs can take it, and a live run's is never taken, however slow: the two criteria about expiry hold with no time to choose. Tried first under Git Bash, with both `kill -KILL` and `taskkill /F`. On a filesystem with no locks, the hook rewrites without a claim, as in ticket 04.
- **Limits.** At most 5 rewrites in one run. A rewrite is given up on after 60 s (one takes about 3 s): its process group gets TERM, then KILL 2 s later. The board script now removes its unfinished files on TERM.
- **After a failed rewrite** the run stops and the next event tries again, so a change made during a failing rewrite waits for that event too.
- **Ten runs at once** may make at most 3 rewrites in the test: the one going, one for changes made during it, and one by a run that looked before a rewrite ended and claimed after.
- **After review.** The review showed that a rewrite outliving its killed run could put an older page back, and that nothing timed it any more if it hung. The board script now leaves a page in place whose run began reading later than it did, which also covers a slow run by hand. The process that holds the claim and times the rewrite leaves the hook's process group, so killing the hook doesn't stop it. Once the page is replaced, giving up no longer comes between it and its version file; no test covers that moment. Each of the other changes has a case that fails without it.
- **Still possible:** if the process holding the claim is itself killed while its rewrite hangs, that rewrite is left running. It doesn't block later ones.
- **Process starts** for a rewrite went from 3 to 5, still within ticket 04's bound of 5: one for the claim and one for looking again. The others are unchanged (0 with no page, 1 with nothing changed).
- **The new cases catch the faults they name.** Copies of the hook that never looked again, had no lock, or stopped only the first process each failed the matching cases, as did a board script without its TERM handler. The two-worktrees and by-hand cases passed before the change too: they guard what already held.
- **Suites.** `bash tests/all.sh --since 5ddbe38`: 5 suites passed, 75 s. After the review fixes, `bash tests/all.sh`: all 11 passed, 365 s, over the 300 s budget. `drift-check.test.sh`: 198 passed. `bash tests/page-check.sh live clean` passed; its other groups weren't run, since the page and its data are unchanged.
