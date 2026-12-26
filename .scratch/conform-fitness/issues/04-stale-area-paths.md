# 04: A commit can't leave Area paths stale

**What to build:** Moving or deleting code can't silently strip it of its owner. The drift check denies the commit until the Area table is updated in that same commit. Spec: `../spec.md` (stories 6, 7).

**Blocked by:** 03 (Each Area answers for its own source).

**Status:** ready-for-agent

- [ ] A commit that removes the last file an Area path matches is denied until the table is updated
- [ ] A commit that renames a file from an owned path to an unclaimed one is denied until the table is updated
- [ ] No trailer overrides either denial
- [ ] A pattern that already matched nothing before the commit is not a finding
- [ ] The installed rules say to update the table on any move or removal, and the README describes both denials
