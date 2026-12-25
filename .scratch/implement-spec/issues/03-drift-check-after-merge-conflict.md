# 03: Drift check when `git commit` finishes a conflicted merge

**What to build:** `merge` commands pass the drift check, but after a conflict the merge is finished with `git commit`, which `hooks/drift-check.sh` appears to check as an ordinary commit: it has no test for a merge in progress. A merge that brings in source changes without a Requirements area file could then be refused. This comes from reading the code and has not been reproduced. Reproduce it first, and fix it if confirmed.

**Blocked by:** None

**Status:** ready-for-agent

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] A case in `tests/drift-check.test.sh` finishes a conflicted merge with `git commit`, where the incoming side changes source under a `Requirements: unchanged` trailer, and the comments record what the check did before any fix
- [x] If it was refused: the user has agreed what the check should do with a merge commit (including changes made while resolving the conflict) before it is changed
- [x] The README's drift check section says what happens to a merge finished with `git commit`
- [x] `bash tests/all.sh` passes in full, with the `drift-check.test.sh` pass count in the comments

## Comments

**2026-12-25, reproduction (hook unchanged).** Confirmed: the check refuses. The `merge:` cases in `tests/drift-check.test.sh` leave a conflicted merge of a branch that changed `src/app.ts` under a `Requirements: unchanged` trailer, resolve and stage it, then commit. They assert today's deny, so they pass now and need rewriting once the behaviour is decided.

What the hook did with a merge in progress (git 2.56, repo with the workflow adopted):

| Command and state | Result |
|---|---|
| `git commit` | denied: needs the message up front |
| `git commit --no-edit`, or `-F .git/MERGE_MSG` | denied: source files without an area file (the incoming ones too, not only the conflicted one) |
| `git commit -m "Merge" -m "Requirements: unchanged — <reason>"` | allowed |
| `git merge --continue` | allowed: no check, it is a `merge` command |
| `git merge --no-commit` with no conflict, then `git commit --no-edit` | denied, as above |
| Conflict resolved to our side, no other incoming change | allowed: nothing staged against `HEAD` |
| Resolution adds a new source file, incoming side brought an area file | allowed: that area file satisfies the check for the whole merge |
| Incoming side has a requirement with two "shall"s | denied by the "shall" check, although the merge did not write it |

The hook is not changed until the user agrees what it should do.

**2026-12-25, decision.** The user chose "check only the resolution": source matching the other branch or git's clean automatic merge passes; hand-resolved or newly added source needs a changed area file or a trailer; only an area file changed in the resolution counts; "shall" and trace findings already on either parent don't count; `git merge --continue` stays unchecked.

**2026-12-25, fix.** The resolution is every path whose staged version differs from `HEAD`, from `MERGE_HEAD` and from `git merge-tree --write-tree` of the two (its conflicted paths never count as matching it). `git merge-tree -h` and `git-merge-tree.html` (git 2.56) give the exit codes used: 0 clean, 1 conflicts, anything else no result. The merge is computed in a scratch repo that reads no config or attributes from the checked repo, so a `merge=union` attribute staged in the resolution can't shape it. An octopus merge, unrelated histories or any other `merge-tree` failure gets the ordinary check. A file resolved to our side equals `HEAD`, so it was never checked and still isn't.

**Out of scope, not tested:** a conflicted `cherry-pick`, `revert` or `rebase` finished with `git commit` is still checked as an ordinary commit, and probably refused the same way.

**2026-12-25, tests.** `bash tests/all.sh` passes in full (all 11 suites): `drift-check.test.sh` 218 passed, 0 failed, 0 skipped. The run took 333 s, over its 300 s budget (a warning, not a failure). Against the unchanged hook, 13 of the `merge:` cases fail.
