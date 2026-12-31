# 01: Make the commit guard finish quickly

**What to build:** A commit Claude makes in this repo is checked in under two minutes on the Windows laptop. The guard (syntax check, template checks, drift check `smoke:` cases) took 218 s on 2026-12-31. Its limit was 120 s, so it was cancelled and every commit went ahead unchecked. The limit is now 600 s with `"onFailure": "block"`, which closes the gap and leaves each commit waiting about 4 minutes.

Measure each part on its own before choosing a fix. Running only the checks that cover what the commit changes is one option; the test runner's `# Covers:` headers already say which suite covers what. What the guard fails closed on today stays blocked.

The full suite also took 932 s that day, against 527 s recorded six days earlier. Note whether the slowdown is the machine or the code.

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] The ticket's notes give the time of each part of the guard, measured on its own
- [x] A commit that changes the drift check, and one that changes only docs, are each checked in under 120 s
- [x] A commit that stages a shell syntax error, a broken template or a failing `smoke:` case is still blocked, each tried once
- [x] The docs say what the guard runs and how long it takes
- [x] A trial confirms that a hook running past its limit blocks the commit, since the docs' statement of this was not confirmed. If it can't be tried, leave this box unticked, set `Status: ready-for-human` and write down the exact trial

## Notes (2026-12-31, Windows laptop, 4 cores, 8 threads)

**Each part on its own, before the change:** shell syntax check 1.3 s, `for` loop check 0.3 s, template checks 18.4 s, `smoke:` cases 159 s (35 cases).

**Why the smoke cases were slow:** run one at a time they added up to about 300 s. One case (the message of a commit fed by a heredoc, 50 hook calls) took 128 s of it on a single worker, so more workers didn't help. One hook call takes about 2.3 s.

**Fix:**
- That case is now four (one per commit option, one for the tab and CRLF messages), with the same assertions.
- The test harness builds the hook's input JSON in bash, not with a `perl` per call. Checked against `JSON::PP` by hand on quotes, backslashes, newlines, control characters and non-ASCII text.
- The guard runs the template checks and the `smoke:` cases side by side.
- The `smoke:` cases run only when the changes select the drift check suite (`bash tests/all.sh --since HEAD --list`).

**After:** a drift check change took 113 to 114 s, a docs-only change 27 s. The margin for the first is about 6 s.

**Blocked, each tried once** by running the guard with staged changes in a scratch clone: a shell syntax error (exit 2, 3 s), a broken `templates/claude-md-section.md` (exit 2, 25 s), a changed drift check deny message (exit 2, 113 s, naming the failing `smoke:` cases).

**Hook past its limit** (Claude Code 2.1.358, headless `claude -p` in a scratch repo, a `PreToolUse` hook with `"onFailure": "block"`): sleeping 2 s with a 30 s timeout, the commit was made; sleeping 60 s with a 5 s timeout, the tool returned "timed out; blocking because onFailure is "block"" and no commit was made.

**The 932 s full run, machine or code:** both, mostly code. At `9fcd598`, where 527 s (full run, side by side) and 423 s (drift check suite alone, 421 cases) were recorded, today's machine takes 626 s and 483 s, so it is 14 to 19% slower. A full run of the finished work passed in 898 s, so about 100 s of the increase is the machine and 270 s the code: more drift check cases (532 now, all passing) and a hook that does more per call, among others.

**What the guard no longer catches:** the `smoke:` cases now run only for changes that select them. If `HEAD` already fails one (a commit made outside Claude, a merge, a rebase), a later commit of docs or of other suites' files passes, where it was blocked before. The full suite still catches it, and ticket 02 would run that on every push.
