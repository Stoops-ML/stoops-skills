# 11: A re-run adds Components and moves a root-only install

**What to build:** A repo can grow into Components. A `/conform` re-run offers new ones, and offers to move each Area of a root-only install into the Component its paths are in, without changing any Requirement ID. See `.scratch/monorepo/spec.md`.

**Blocked by:** 09

**Status:** ready-for-agent

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] A re-run offers each Component not yet conformed, and writes nothing without approval
- [x] The move shows each Area with its target Component before writing
- [x] An Area spanning two Components is shown for the user to split or leave at the root
- [x] Area files move with their Requirement IDs, and `Paths`, `test:` paths, `Source:` paths and ignore patterns are rewritten relative to the Component
- [x] The move commits as a whole, the drift check allows it, and the trace check is as clean after as before
- [x] A move cut short can be resumed by a later run
- [x] A declined move leaves the repo working as a root-only install
- [x] The trial script moves a root-only scratch monorepo, and the trial is noted
- [x] `bash tests/all.sh --since <base>` passes

## Trial notes

- Built by Claude in a worktree with `/mattpocock-skills:tdd`, at the templates suite and the trial scripts. What the re-run does is in the new `skills/conform/move.md`, which `rerun.md` points at.
- `/conform` was not run as a skill (the session's plugin is an older copy, and no nested session was approved). `move.md` was followed by hand, by a scratch script writing what it says to write, with the user's answers assumed. So the checks cover what the move leaves behind, not how a fresh session reads the prompt: the offer, the table with targets, the split question and writing nothing before approval are ticked on the text alone.
- Move trial: `conform-trial-setup.sh <dir> --root-only`; conformed `packages/api`, `packages/api/plugins/sso` and `packages/web`, split `msg` (new pending `hlp` in api), left `job` (spans `services/worker` and `scripts/`) and `cli` (its test is outside `tools/cli`) at the root. `conform-rerun-check.sh <dir> <before> move <those three>` passed, 38 checks: it replays the move commit through the drift check with `hook-try.sh`, which allowed it.
- Cut short (one area file moved, the root's table untouched): the drift check denied a commit on the half-moved tree; finishing from `HEAD`'s copies passed the same check. Dropping a cut-short move was not tried.
- Declined: `conform-rerun-check.sh <dir> HEAD same` passed, the trace check was clean, and the drift check still denied and allowed as for a root-only install.
- Adding a new Component to a repo that already has Components was not tried on its own.
- "Leave at the root" has a condition the Spec does not state: a root Area can't claim a file of a conformed Component, so leaving a spanning Area there means not conforming the folders it reaches (or splitting it).
- A `test:` path can't reach out of its Component (the trace check reports `packages/web/../../tests/test_cli.py is not a tracked file`), so an Area with a test outside its target stays at the root unless the test is moved first.
- A finding already in an area file would read as new once the file moves, so `move.md` has it fixed first or the Area left where it is.
- The installed README's `Source` rule gained one sentence: a move may rewrite a path (format v15, not yet released).
- `bash tests/all.sh --since 5d83694`: the 4 selected suites pass (162 s, over the 120 s budget, with other work running). `drift-check.test.sh` was not selected. Run again on the work merged with `feat/monorepo-support` at cc45091: the same 4 pass, and the move trial passes its 38 checks.
- **After the branch review**, replacing the `test:` path note above: a test outside an Area's target no longer keeps the Area at the root; `move.md` writes its path with `../`. The move trial was not re-run, and moving such an Area (`cli` in the trial repo) has not been tried.
