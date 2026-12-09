# 02: Drift check denies a commit that adds or rewrites a two-"shall" requirement

**What to build:** In `hooks/drift-check.sh`, before the existing allow when an area file is staged: for each requirement in a staged area file whose Statement in the index differs from its Statement at `HEAD` (or that is new), count "shall" with `lib/req-check.sh`'s rule and deny if it's above one. Match requirements by Requirement ID across all area files, so moving one between files isn't a change. Deny message names each file and ID and says to split the requirement (error or rejection behaviour is its own requirement). Fails closed, under `CODING_STANDARDS.md` § Drift check hook.

**Blocked by:** 01

**Status:** ready-for-agent

- [ ] Staging a new requirement with two "shall"s is denied, and the message names the file and ID (`tests/drift-check.test.sh`, at the hook's one seam)
- [ ] Rewriting an existing one-"shall" Statement to have two is denied (same)
- [ ] A commit that edits only an attribute of a requirement whose Statement at `HEAD` already has two "shall"s is allowed; the case first asserts that `HEAD` holds the two-"shall" Statement (same)
- [ ] Moving a two-"shall" requirement unchanged from one area file to another is allowed (same)
- [ ] The count reads the staged blob: a working-tree fix left unstaged doesn't turn a deny into an allow (same)
- [ ] A repo with no `docs/requirements/README.md` is unaffected (existing cases pass unedited)
- [ ] A `smoke:` case covers the deny, so the pre-commit hook runs it
- [ ] `bash tests/drift-check.test.sh` passes; give the pass count in the notes
