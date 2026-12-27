# 04: A commit can't leave Area paths stale

**What to build:** Moving or deleting code can't silently strip it of its owner. The drift check denies the commit until the Area table is updated in that same commit. Spec: `../spec.md` (stories 6, 7).

**Blocked by:** 03 (Each Area answers for its own source).

**Status:** ready-for-agent

- [x] A commit that removes the last file an Area path matches is denied until the table is updated
- [x] A commit that renames a file from an owned path to an unclaimed one is denied until the table is updated
- [x] No trailer overrides either denial
- [x] A pattern that already matched nothing before the commit is not a finding
- [x] The installed rules say to update the table on any move or removal, and the README describes both denials

## Trial notes

- No trial: every criterion is checked at the drift check's seam (`stale:` cases in `drift-check.test.sh`) or in `templates.test.sh`.
- The format version stays v13, as in ticket 03.
- "Updated" for a moved file means the staged table claims its new path. Dropping the old path from the table doesn't pass it (story 7). A move to an exempt path isn't a finding.
- The hook pairs renames with `git diff -M50% -l0 --no-rename-empty`, so the repo's rename settings don't change the answer.
