# 01: Review stops flagging `/conform`'s own output

**What to build:** In a conformed repo, `/code-review` no longer raises findings on what `/conform` and the retire step produce: pinned sources of deleted docs, existing test names without a Requirement ID, and *approved* requirements for untested behaviour. A second `Source:` and a bug fix with no ticket get defined formats. The format version goes up, so conformed repos pick the changes up. Spec: `../spec.md` (stories 18-20, 25, 26).

**Blocked by:** None (can start immediately).

**Status:** resolved

- [x] A `<path> @ <sha>` source that `git show` can read is not flagged; one it can't read is
- [x] A Requirement ID is demanded only in the names of tests added in the range, whatever the `Source:`
- [x] An *approved* requirement is flagged as unimplemented only when its code also lands in the range
- [x] The requirements format says a second source is appended to the same `Source:` line after `; `
- [x] A bug fix with no ticket writes `fix: <one-line description>`, and the path-exists review rule skips it
- [x] The format version is raised, a frozen copy of the previous version's text is kept for upgrade trials, and the templates suite passes
- [x] A conventions trial raises the seeded faults and none of the cases that must not be flagged

## Trial notes

- Format v12 to v13. The v12 README, `CLAUDE.md` section and review text are frozen in `tests/fixtures/`.
- Conventions trial, 2026-12-27, in `../stoops-trial-fitness-01` (a copy of `stoops-trial-08` at `main`), with the reworked `tests/conventions-trial-seed.sh`. The seed built the repo's commits, so they were not checked against the drift check. Both `/code-review` axes ran as sub-agents following the skill. Standards raised all 11 seeded faults and none of the OK cases; Spec flagged none of the OK cases.
- Full run: every suite passed (`drift-check.test.sh` 484 passed, 0 failed).
- After the review fixes reworded rule 4 of the review text, the seed was re-run and the Standards axis repeated: all 11 faults raised, none of the OK cases.
