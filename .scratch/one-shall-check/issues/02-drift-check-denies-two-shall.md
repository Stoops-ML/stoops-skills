# 02: Drift check denies a commit that adds or rewrites a two-"shall" requirement

**What to build:** In `hooks/drift-check.sh`, before the existing allow when an area file is staged: for each requirement in a staged area file whose Statement in the index differs from its Statement at `HEAD` (or that is new), count "shall" with `lib/req-check.sh`'s rule and deny if it's above one. Match requirements by Requirement ID across all area files, so moving one between files isn't a change. Deny message names each file and ID and says to split the requirement (error or rejection behaviour is its own requirement). Fails closed, under `CODING_STANDARDS.md` § Drift check hook.

**Blocked by:** 01

**Status:** resolved

- [x] Staging a new requirement with two "shall"s is denied, and the message names the file and ID (`tests/drift-check.test.sh`, at the hook's one seam)
- [x] Rewriting an existing one-"shall" Statement to have two is denied (same)
- [x] A commit that edits only an attribute of a requirement whose Statement at `HEAD` already has two "shall"s is allowed; the case first asserts that `HEAD` holds the two-"shall" Statement (same)
- [x] Moving a two-"shall" requirement unchanged from one area file to another is allowed (same)
- [x] The count reads the staged blob: a working-tree fix left unstaged doesn't turn a deny into an allow (same)
- [x] A repo with no `docs/requirements/README.md` is unaffected (existing cases pass unedited)
- [x] A `smoke:` case covers the deny, so the pre-commit hook runs it
- [x] `bash tests/drift-check.test.sh` passes; give the pass count in the notes

## Trial notes

- Built test-first at the hook's one seam (`tests/drift-check.test.sh`, the `shall:` cases). No trial needed: this ticket changes the hook, not a skill.
- To compare Statements by the same boundaries req-check counts in, `lib/req-check.sh` gained `--statements` (each live requirement's file, ID and Statement, NUL-terminated); tested at its command line in `tests/req-check.test.sh`. The count and the "more than one" rule still come only from req-check's default mode.
- The base is `HEAD`, or `HEAD`'s parent on `--amend` (as for the rest of the hook), so an amend can't keep a two-"shall" requirement the amended commit added.
- Fails closed: a staged area file req-check can't parse is denied with req-check's reason, naming the file and line (any other req-check failure on the staged side denies the same way), and req-check output the hook can't parse exits non-zero. A base whose area files can't be parsed counts as having no Statements, which is stricter, not looser.
- Added beyond the criteria: amend, unparseable heading, deleted area file, and no README with a two-"shall" requirement staged.
- Full suite: every suite passed; `drift-check.test.sh` 177 passed, 0 failed (168 before, plus the 9 `shall:` cases).
- Review (Standards and Spec, follow-up commit). Fixed:
  - A NUL byte in a staged Statement cut it short where `--statements` separates fields, so a rewrite to two "shall"s could match a one-"shall" Statement at `HEAD` and pass (fail-open, reproduced by the reviewer). req-check now exits 2 on a NUL byte, and the hook denies.
  - The area-file rule is now one `is_area_file` predicate, shared by the staged sort and the base listing.
  - `deny_unreadable_area` says which of its caller's names it reads.
  - New cases: a two-"shall" Statement reworded to another two-"shall" one is denied; one deny message names several findings across files; the NUL rewrite is denied. The no-README case now asserts the file is staged.
  - The spec's Script bullet notes `--statements`.
- Declined:
  - The two `--statements` read loops do different things with what they read.
  - Copying a grandfathered requirement into a second area file passes. That is a duplicate ID across files, outside this ticket.
  - A symlinked area file is checked as its link text. Low priority.
- After the fixes: `drift-check.test.sh` 180 passed, 0 failed; `req-check.test.sh` and `syntax-check.test.sh` pass. The other suites were not rerun: they do not run the hook or req-check.
