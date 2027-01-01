# 10: Drafting, ADR pass and retiring across Components

**What to build:** Every step of `/conform` after the install works for an Area, ADR or legacy requirements doc in any Component. See `.scratch/monorepo/spec.md`.

**Blocked by:** 09

**Status:** ready-for-agent

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] Drafting an Area writes its file in its Component with Component-relative paths, and reads the ADRs of that Component and the root
- [x] Gap and bug tickets go in the Component's `.scratch/conform/`
- [x] The ADR pass covers the root and every Component, each with its own numbering
- [x] The retire step finds legacy requirements docs in any Component, writes what is kept in the right Component, fixes links across the repo, and waits for open tickets wherever they are filed
- [x] The trial on a scratch monorepo drafts an Area in a Component and retires a doc, and is noted
- [x] `bash tests/all.sh --since <base>` passes

## Trial notes

- Built by Claude in a worktree with `/mattpocock-skills:tdd`, at the templates suite and the trial scripts. Each later step's file (`draft-area.md`, `adr-pass.md`, `retire.md`) says what a monorepo changes and points at `components.md` "Rules for every step".
- `/conform` was not run as a skill (the session's plugin is an older copy). Its text was followed by hand: a scratch script wrote the files it says to write, with the user's answers assumed. So the checks cover what each step leaves behind, not how a fresh session reads the prompts, searches for legacy docs and links, or asks for answers.
- Monorepo trial: `conform-trial-setup.sh <dir> --monorepo --adrs --legacy`, Components approved `packages/api` and `packages/web`. After the install, `--monorepo` passed; after the ADR pass, `--adrs <install-commit>` (root) and `--component-adrs packages/api` passed; after drafting `aut` in `packages/api`, `--drafted packages/api aut authentication.md` passed. The other two Areas were marked reviewed with one-line stand-ins, then `packages/api/docs/specs/authentication.md` was retired (AUTH-12 discarded, AUTH-13 as an ADR of `packages/api`, AUTH-14 as a requirement of `aut`) and `--retired packages/api <doc>` passed.
- The wait for open tickets filed in a Component (the `Blocked by:` line) is text only: no script checks it, and it was not tried.
- A `test:` path can't reach a test outside its Component: `lib/trace-check.sh` joins it to the Component's folder and doesn't resolve `../`. `draft-area.md` says to write `test: TBD` and list that test for review.
- `bash tests/all.sh --since 5d83694`: the 3 selected suites pass (34 s).
- **After the branch review**, replacing the `test:` path note above: `draft-area.md` now writes a test outside the Component with `../`. What the ADR pass and the retire step do in a monorepo moved from `adr-pass.md` and `retire.md` to sections of `components.md`, and the `.scratch/` and `docs/` exemption is stated once. Checked by `bash tests/templates.test.sh`; no trial was re-run.
