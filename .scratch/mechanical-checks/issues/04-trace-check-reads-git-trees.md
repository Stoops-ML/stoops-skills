# 04: The trace check reads git trees

Status: resolved

**What to build:** The hook hands the trace check two trees instead of building two checkouts, and the trace check decides which changed files matter.

**Blocked by:** None (can start immediately)

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] The trace check accepts a git tree, and still reads the working tree for `/conform`
- [x] The hook makes no checkout
- [x] Removing or renaming a test that a Verification names is denied, also in a file such as `AuthTest.java` that matches no test pattern
- [x] Matching paths against patterns, and the rule for what an area file is, each live in one place
- [x] `.drift-ignore` comes from `HEAD` when the hook asks
- [x] CRLF files and `.gitattributes` give the same findings on every OS as before
- [x] A commit that stages a test on a generated 5,000-file repo is timed before and after (before: about 22 s)
- [x] The drift check suite is timed before and after, run on its own, and `docs/agents/workflow.md` gives the new time
- [x] `bash tests/all.sh` passes

## Trial notes

- **Interface.** `bash lib/trace-check.sh <tree> [<base>...]` reads git trees; with no arguments it reads the working tree. With bases it prints only new findings, and exits 0 unless a file differing from the first base is an area file, the README, a test file, or a path found on a `- Verification:` line of the tree. The shared rules are in `lib/paths.sh`.
- **5,000-file repo, a test staged** (5,002 files, every test citing a requirement; CPU about 10% at the start, no other suite running). Three runs each, in turn: before 15.1, 15.8, 15.0 s; after 5.4, 5.5, 6.3 s. The first "before", taken before any change with the machine otherwise unwatched, was 22.2, 20.4, 22.8 s.
- **12,000-file repo, a test staged** (12,002 files, every test citing a requirement; CPU 2% at the start, no suite running). Three runs each, in turn: before this ticket (`95a1e1d`) 27.1, 26.4, 26.7 s; after the review fixes 9.7, 9.5, 9.6 s. The spec's Problem Statement cites about 35 s.
- **After the review fixes** (fewer program starts on the commit path). A commit of source only on a two-file repo, five runs each, in turn: `95a1e1d` 1.7–1.9 s, before the fixes 2.9–3.4 s, after 2.3–2.5 s. The drift check suite on its own: 423 s (421 cases). Full suite: all 10 pass, 527 s (over the 300 s budget).
- **A commit of source only** now runs the trace check, since only it knows whether a file a Verification names changed. On a two-file repo: before 2.0–3.6 s, after 3.4–6.0 s (five runs each, same conditions).
- **Drift check suite**, each run by itself with no other suite running (CPU 4–19% when sampled before and after): 471 s before (394 cases, the integration branch at ticket 03), 516 s after (398 cases). Other runs on a loaded machine (other agents' suites) ranged from 422 s to 903 s and aren't comparable.
- **Full suite.** `bash tests/all.sh`: all 10 suites pass, `drift-check.test.sh` 398 passed, 650 s (over the 300 s budget).
- **Differences from the checkouts.**
  - Every tree is now read with `HEAD`'s `.drift-ignore`. Before, the staged checkout used the staged one. So a commit that adds a `.drift-ignore` pattern is checked without it: an added pattern that hides a stale Citation only takes effect from the next commit. The exception, added on 2026-12-26 after review: while `HEAD` has no requirements README, the commit installs the workflow and its own `.drift-ignore` applies.
  - Blobs are read as git stores them, so `ident`, `working-tree-encoding` and `eol` attributes no longer change what the check reads.
  - A Citation in a symlink's target is no longer read (`git grep` passes over symlinks).
  - Dot files such as `docs/requirements/.draft.md` are now area files for the trace check too, as they already were for the "shall" check.
- **Not tried.** WSL or Linux; `/conform` by hand (its command line is unchanged and `trace-check.test.sh` covers it).
