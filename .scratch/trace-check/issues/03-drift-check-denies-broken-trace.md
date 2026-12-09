# 03: Drift check denies a commit that adds a broken trace

**What to build:** In `hooks/drift-check.sh`, on a commit that stages an area file or a test file (by the shared patterns from 01), run `lib/trace-check.sh` against the base tree (`HEAD`, or its parent on `--amend`, as for the rest of the hook) and against the index, and deny only findings present in the index but not in the base. The deny message lists each new finding and says to fix the trace in the same commit; there is no override trailer. Fails closed under `CODING_STANDARDS.md` § Drift check hook: a trace-check error on the index side denies.

**Blocked by:** 02

**Status:** ready-for-agent

- [x] Renaming a test named in an untouched area file's Verification is denied, and the message names the area file and ID (`tests/drift-check.test.sh`, at the hook's one seam)
- [x] Deleting a test file named in a Verification is denied (same)
- [x] Staging a test that cites a mistyped Requirement ID, and one citing a retired requirement, are each denied (same)
- [x] Marking a requirement `implemented` with `test: TBD` is denied (same)
- [x] In a repo whose `HEAD` already has a broken trace (the case first asserts it), a commit that adds no new one is allowed, and one that adds a second is denied naming only the new one (same)
- [x] The check reads the staged blobs: a working-tree fix left unstaged doesn't turn a deny into an allow (same)
- [x] A commit staging neither an area file nor a test file doesn't run the trace check; a repo with no `docs/requirements/README.md` is unaffected (existing cases pass unedited)
- [x] A `Requirements: unchanged — <reason>` trailer doesn't let a broken trace through (same)
- [x] A `smoke:` case covers the deny, so the pre-commit hook runs it
- [x] `bash tests/drift-check.test.sh` passes; give the pass count in the notes

## Notes

- The hook checks out the index (`git write-tree`) and the base tree into scratch repos that borrow the checked repo's objects (alternates), and runs `lib/trace-check.sh` in each, so the trace check reads the staged blobs, not the working tree. A trace check error on the base counts as no findings there (stricter); one on the index denies with its reason.
- The test-file patterns and the gitignore matcher now load before the area-file branch, since the trace check needs them for area-only commits too; `matching_sources` now calls a shared `matching_paths`.
- One existing case changed: "shall: editing only an attribute…" marked a requirement `implemented` with no Verification, which the trace check now denies (it stages an area file, so it is not one of the "staging neither" cases). It now moves the requirement to `proposed`, which still edits only an attribute.
- Not covered by design (ticket scope): a commit that deletes or renames a file a Verification names but that matches no test pattern, staging neither an area file nor a test file, isn't trace-checked.
- README's drift check section gains a bullet for the trace deny.
- `bash tests/drift-check.test.sh`: 195 passed, 0 failed (12 new `trace:` cases, one of them `smoke:`).
