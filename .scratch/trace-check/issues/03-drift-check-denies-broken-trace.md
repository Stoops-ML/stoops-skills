# 03: Drift check denies a commit that adds a broken trace

**What to build:** In `hooks/drift-check.sh`, on a commit that stages an area file or a test file (by the shared patterns from 01), run `lib/trace-check.sh` against the base tree (`HEAD`, or its parent on `--amend`, as for the rest of the hook) and against the index, and deny only findings present in the index but not in the base. The deny message lists each new finding and says to fix the trace in the same commit; there is no override trailer. Fails closed under `CODING_STANDARDS.md` § Drift check hook: a trace-check error on the index side denies.

**Blocked by:** 02

**Status:** ready-for-agent

- [ ] Renaming a test named in an untouched area file's Verification is denied, and the message names the area file and ID (`tests/drift-check.test.sh`, at the hook's one seam)
- [ ] Deleting a test file named in a Verification is denied (same)
- [ ] Staging a test that cites a mistyped Requirement ID, and one citing a retired requirement, are each denied (same)
- [ ] Marking a requirement `implemented` with `test: TBD` is denied (same)
- [ ] In a repo whose `HEAD` already has a broken trace (the case first asserts it), a commit that adds no new one is allowed, and one that adds a second is denied naming only the new one (same)
- [ ] The check reads the staged blobs: a working-tree fix left unstaged doesn't turn a deny into an allow (same)
- [ ] A commit staging neither an area file nor a test file doesn't run the trace check; a repo with no `docs/requirements/README.md` is unaffected (existing cases pass unedited)
- [ ] A `Requirements: unchanged — <reason>` trailer doesn't let a broken trace through (same)
- [ ] A `smoke:` case covers the deny, so the pre-commit hook runs it
- [ ] `bash tests/drift-check.test.sh` passes; give the pass count in the notes
