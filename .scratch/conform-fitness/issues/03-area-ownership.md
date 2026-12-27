# 03: Each Area answers for its own source

**What to build:** `/conform` records each Area's source paths in the requirements README's Area table, and the drift check asks every Area a commit touches to answer for itself, so an edit to one Area's requirements no longer excuses another's source. See ADR 0004. Spec: `../spec.md` (stories 1-5, 8-12, 14, 15).

**Blocked by:** 01 (Review stops flagging `/conform`'s own output).

**Status:** resolved

- [x] The Area table has a paths column of comma-separated, gitignore-style patterns anchored at the repo root, and install fills it with the approved paths
- [x] A commit that changes an Area's source is allowed by a change to that Area's file, a trailer naming the Area, or a trailer naming no Area, and denied when only another Area's file changes
- [x] A commit touching several Areas is denied until each has answered
- [x] A `restored` trailer answers only for the Area of the requirement it names
- [x] An unclaimed source file is answered by any area file or trailer, and exempt files stay exempt whatever claims them
- [x] Existing files are judged by the table at `HEAD`, and only paths `HEAD` doesn't have by the staged table
- [x] A table with no paths column, or an Area with no paths, behaves as before
- [x] A merge resolution is held to the same rules for what it wrote
- [x] The installed rules say a new Area's paths are added by the commit that first lands its code, and review flags a new source file no Area claims
- [x] The trace check's behaviour is unchanged with the new column
- [x] The README's drift check section describes ownership

## Trial notes

- The format version stays v13: ticket 01's bump has not been released (the plugin version has not moved since). A repo already upgraded to v13 from a checkout would not pick up this ticket's text.
- The column is headed `Paths`. A pattern with no leading `/` is anchored at the root by the hook, and backticks around a pattern are dropped.
- Full run: every suite passed (`drift-check.test.sh` 504 passed, 0 failed).
- Install trial, 2026-12-27, in `../stoops-trial-fitness-03-install`: `conform` followed by hand (install commit, then a minimal reviewed `aut`), and `conform-trial-check.sh` passed, including its new paths-cell checks.
- Conventions trial, 2026-12-27, in `../stoops-trial-fitness-03`, Standards axis only, run as a sub-agent following `code-review`. It flagged `src/sessions/expiry.py` and not `src/auth/limits.py`, and raised the earlier seeded faults and none of the OK cases. It described req-aut-009 wrongly as `test: TBD`, while flagging it for having no test named for its ID.
- Review fixes: the hook now finds the Area table's header below another table in the section, and the malformed-trailer message names the `(xxx)` form. After them, every suite passed (`drift-check.test.sh` 505 passed, 0 failed).
- Left as is: a row whose code cell is formatted (such as `` `aut` ``) claims nothing, as the trace check reads rows the same way.
