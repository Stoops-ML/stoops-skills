# 03: Drift check when `git commit` finishes a conflicted merge

**What to build:** `merge` commands pass the drift check, but after a conflict the merge is finished with `git commit`, which `hooks/drift-check.sh` appears to check as an ordinary commit: it has no test for a merge in progress. A merge that brings in source changes without a Requirements area file could then be refused. This comes from reading the code and has not been reproduced. Reproduce it first, and fix it if confirmed.

**Blocked by:** None

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [x] A case in `tests/drift-check.test.sh` finishes a conflicted merge with `git commit`, where the incoming side changes source under a `Requirements: unchanged` trailer, and the comments record what the check did before any fix
- [ ] If it was refused: the user has agreed what the check should do with a merge commit (including changes made while resolving the conflict) before it is changed
- [ ] The README's drift check section says what happens to a merge finished with `git commit`
- [ ] `bash tests/all.sh` passes in full, with the `drift-check.test.sh` pass count in the comments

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
