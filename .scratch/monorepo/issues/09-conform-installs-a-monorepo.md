# 09: Conform installs a monorepo

**What to build:** Running `/conform` on an unconformed monorepo proposes its Components and Areas, and installs them in one commit after approval. See `.scratch/monorepo/spec.md`.

**Blocked by:** 08

**Status:** ready-for-agent

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] The `conform` skill proposes Components from workspace manifests, subfolder manifests and `.scratch/` folders, and the user edits the list before anything is written
- [x] Areas are proposed within each Component and at the root, with every non-exempt source path in exactly one Area or ignored
- [x] One commit installs the root README, each Component's README and drift ignore file, and one progress file at the root
- [x] A repo with no Components, and a repo with no source, install as before
- [x] A lost progress file is rebuilt from every drift ignore file
- [x] A scratch monorepo setup and check script covers the install, and the trial is run and noted
- [x] `bash tests/all.sh --since <base>` passes

## Trial notes

- Built by Claude in a worktree with `/mattpocock-skills:tdd`, at the templates suite and the trial scripts. What a monorepo changes is in the new `skills/conform/components.md`, which steps 2 to 5 of `SKILL.md` point at, so that tickets 10 and 11 can add to it.
- `/conform` was not run as a skill (the session's plugin is an older copy, and no nested session was approved). Its text was followed by hand: scratch scripts wrote the files it says to write, with the user's answers assumed. So the checks below cover what the install leaves behind and the skill's `git ls-files` commands, not how a fresh session reads the prompt, proposes the list or takes edits to it.
- Monorepo trial: `conform-trial-setup.sh <dir> --monorepo`; Components approved: `packages/api`, `packages/api/plugins/sso`, `packages/web`, `services/worker`, with `tools/cli` dropped from the list and given a root Area. The drift check allowed the install commit, `conform-trial-check.sh <dir> --monorepo <components>` passed, and the trace check reported nothing.
- Lost progress file: deleted, rebuilt from the five `.drift-ignore` files as `rerun.md` says (by a script), committed, and the same check passed.
- Single-part repo: installed the same way and passed `conform-trial-check.sh <dir> --monorepo` (no Component named). No source: passed `--empty`.
- Drafting, the ADR pass and retiring in a Component are ticket 10; adding Components on a re-run is ticket 11. `draft-area.md` still writes root paths.
- `bash tests/all.sh --since 67d9fef`: the 3 selected suites pass (29 s).

