# 05: Conformed repos get paths on upgrade

**What to build:** A repo conformed before ownership gets the paths column through the upgrade, filled only with paths its owner approves, even when the progress file is gone. Spec: `../spec.md` (stories 13, 14).

**Blocked by:** 03 (Each Area answers for its own source).

**Status:** ready-for-agent

- [x] The upgrade proposes paths for each Area, checks that no path has two owners, and writes only approved ones
- [x] It works with and without a progress file
- [x] Retired Areas get no paths
- [x] Declined or unapproved paths are left empty, and the drift check behaves as before for them
- [x] A re-run trial from the previous version passes its checker

## Trial notes

- The paths are item 6 of `rerun.md`'s "Upgrade", run when the Area table has no `Paths` column. The format version stays v13, as for ticket 03.
- `conform-trial-setup.sh --v12` (with `--no-progress`) builds the previous version's repo; `conform-rerun-check.sh … upgrade` checks the column, each cell, ownership and the drift check.
- Upgrade trials, 2026-12-27, `rerun.md` followed by hand (its mechanical edits applied by script, the user's answers played by the agent), all passing: `../stoops-trial-fitness-05-progress` (v12, all approved), `-05-noprogress` (v12, no progress file, `bil` declined) and `-05-partly` (format v1, `bil` and `cfg` pending). `-05-red` is the same upgrade without item 6, which fails.
- `git ls-files --exclude=/src/auth/` matches nothing in Git Bash, which rewrites the argument; the skill and the checker set `MSYS_NO_PATHCONV=1`.
- `bash tests/all.sh --since 580aeb3` selected every suite (no header names the two trial scripts). `req-check`, `syntax-check`, `board-refresh`, `hook-try`, `ticket-perf`, `ticket-board` and `templates` passed; `drift-check`, `runner` and `trace-check` were stopped unfinished, their code being unchanged.
