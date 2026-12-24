# 03: Drift check when `git commit` finishes a conflicted merge

**What to build:** `merge` commands pass the drift check, but after a conflict the merge is finished with `git commit`, which `hooks/drift-check.sh` appears to check as an ordinary commit: it has no test for a merge in progress. A merge that brings in source changes without a Requirements area file could then be refused. This comes from reading the code and has not been reproduced. Reproduce it first, and fix it if confirmed.

**Blocked by:** None

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] A case in `tests/drift-check.test.sh` finishes a conflicted merge with `git commit`, where the incoming side changes source under a `Requirements: unchanged` trailer, and the comments record what the check did before any fix
- [ ] If it was refused: the user has agreed what the check should do with a merge commit (including changes made while resolving the conflict) before it is changed
- [ ] The README's drift check section says what happens to a merge finished with `git commit`
- [ ] `bash tests/all.sh` passes in full, with the `drift-check.test.sh` pass count in the comments
