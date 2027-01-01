# 12: End-to-end trial and README

**What to build:** Monorepo support is tried as a whole and documented. See `.scratch/monorepo/spec.md`.

**Blocked by:** 02, 10, 11

**Status:** resolved

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] On a scratch monorepo: install, draft an Area, commit code that the drift check denies and then allows, and see the board and page across Components; the trial notes say what was run (manual)
- [x] The README says what a Component is and how the board and `/conform` treat one, and `bash tests/templates.test.sh` passes
- [x] `docs/agents/trials.md` says how to run the monorepo trials
- [x] `bash tests/all.sh --since <base>` passes

## Trial notes

- Built by Claude in a worktree, on b4cbcf7, with no other agents running. No script or test changed, so there was no test to write first. Not reviewed.
- `/conform` was not run as a skill (the session's plugin is an older copy, and no nested session was approved). Its text was followed by hand: scratch scripts wrote what `SKILL.md` step 5, `components.md` "Install" and `draft-area.md` say to write, with the user's answers assumed. So the trial covers what is left behind and what the checks, the board and the page do with it, not how a fresh session reads the prompts.
- **Install.** `conform-trial-setup.sh <dir> --monorepo`; Components `packages/api`, `packages/api/plugins/sso`, `packages/web` and `services/worker`, with `tools/cli` left off and given a root Area. `hook-try.sh` allowed the install commit, `conform-trial-check.sh <dir> --monorepo <components>` passed every check, and `lib/trace-check.sh` reported nothing.
- **Draft.** `aut` in `packages/api`, with one gap ticket in `packages/api/.scratch/conform/`. `--drafted packages/api aut authentication.md` passed every check.
- **Drift check**, through `tests/hook-try.sh`. A change of the lockout limit in `packages/api/src/auth/login.py` was denied alone, naming `packages/api/docs/requirements/authentication.md`, and still denied with `unchanged (sso)`; with the area file and its test it was allowed. A new unclaimed file in `packages/web` was denied, also with `packages/api`'s area file staged, and allowed with `Requirements: unchanged — seed data only`. The trace check was clean afterwards.
- **Board.** Tickets added in `packages/web` (blocked by the gap ticket's path) and in the nested `sso` (blocked by a path that names no ticket). `board.sh --html --no-open`, run from `packages/web/src`, printed all five features, root first, showed `blocked by packages/api/conform 01` and the other marked `(broken)`, and wrote the one page at the root. `board.sh packages/api`, `board.sh checkout` (both Components' features) and an unknown name behaved as the README says.
- **Page.** Seen in a headless Chrome screenshot: Features grouped under their Components in the sidebar and the list, Up next with paths from the repo root, and the broken blocker flagged. In the list, the blocker column cuts a Component's blocker short (`blocked by packag…`), so which ticket it is doesn't show there; not changed here.
- The README's Components text is a `### Monorepos` subsection and two lines in "The ticket board", so the `##` sections that `templates.test.sh` pins are unchanged. `bash tests/templates.test.sh` passes; the prose was checked by hand.
- `bash tests/page-check.sh`, every group including `speed`, ended `all passed` (see tickets 02 and 03). The timings for ticket 04 are recorded there.
- `bash tests/all.sh --since df3d467`, the base of the whole branch: 9 suites selected (only `runner` skipped), all pass, `drift-check.test.sh` with 609 passed, 0 failed. It took 1042 s on the idle machine, well over the 120 s budget for a selective run and the 300 s for a full one.
- **After the branch review.** The list wraps a blocker instead of cutting it off, so a Component's blocker reads whole without hovering. Two new `blockers:` cases of `tests/page-check.py` failed first and pass now; `bash tests/page-check.sh`, every group, ended `all passed`.
- 04 is off `Blocked by:`: it waits only on the user's call about its criterion 6, and this ticket needed only the code that landed.
