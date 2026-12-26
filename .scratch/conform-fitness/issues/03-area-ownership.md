# 03: Each Area answers for its own source

**What to build:** `/conform` records each Area's source paths in the requirements README's Area table, and the drift check asks every Area a commit touches to answer for itself, so an edit to one Area's requirements no longer excuses another's source. See ADR 0004. Spec: `../spec.md` (stories 1-5, 8-12, 14, 15).

**Blocked by:** 01 (Review stops flagging `/conform`'s own output).

**Status:** ready-for-agent

- [ ] The Area table has a paths column of comma-separated, gitignore-style patterns anchored at the repo root, and install fills it with the approved paths
- [ ] A commit that changes an Area's source is allowed by a change to that Area's file, a trailer naming the Area, or a trailer naming no Area, and denied when only another Area's file changes
- [ ] A commit touching several Areas is denied until each has answered
- [ ] A `restored` trailer answers only for the Area of the requirement it names
- [ ] An unclaimed source file is answered by any area file or trailer, and exempt files stay exempt whatever claims them
- [ ] Existing files are judged by the table at `HEAD`, and only paths `HEAD` doesn't have by the staged table
- [ ] A table with no paths column, or an Area with no paths, behaves as before
- [ ] A merge resolution is held to the same rules for what it wrote
- [ ] The installed rules say a new Area's paths are added by the commit that first lands its code, and review flags a new source file no Area claims
- [ ] The trace check's behaviour is unchanged with the new column
- [ ] The README's drift check section describes ownership
