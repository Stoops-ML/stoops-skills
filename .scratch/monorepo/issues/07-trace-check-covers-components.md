# 07: The trace check covers Components

**What to build:** Traces and Citations resolve across a monorepo, with the paths in a Component's area files written relative to the Component. See `.scratch/monorepo/spec.md`.

**Blocked by:** 05

**Status:** ready-for-agent

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] `test:` paths and `Source:` paths in a Component's area files resolve from the Component
- [x] A Citation or a test may cite a requirement of any Component
- [x] A Requirement ID defined in two Components is a finding naming both
- [x] `.scratch/` at any depth and each conformed Component's `docs/` are not read for Citations, and each Component's drift ignore file applies
- [x] The requirements check accepts a Component's area file
- [x] Both checks give the same answer from any folder of the repo
- [x] The drift check's run of the trace check on a commit covers Components
- [x] A repo with no Components gets the same output as before
- [x] `bash tests/all.sh --since <base>` passes

## Trial notes

- Built by Claude in a worktree with `/mattpocock-skills:tdd`, at the command lines of the trace check and requirements check and the drift check's hook JSON. No trial script applies (no change to a skill, template, page or hook registration).
- The drift check needed no change: its run of `lib/trace-check.sh` on a commit now covers Components, and the suite gives a case. The requirements check needed none either: it reads any path it is given.
- `Source:` paths: no check reads them, so there is nothing to resolve in code. That they are relative to the Component is installed text (ticket 08).
- Findings give paths from the repo root, also where an area file writes them relative to its Component.
- A Requirement ID is a duplicate when the area files of two folders define it, retired copies included, the root counting as a folder. Within one folder nothing changed.
- The root's drift ignore file still applies to every file; a Component's only to the files of that Component (the nearest conformed one).
- Shared with ticket 06: `Components::read` (`lib/components.pl`) gives the drift ignore files; `ignored_paths` (`lib/paths.sh`) applies them for the trace check. Which folders a Component's ignore file covers goes by the tree it is read from, as in the drift check. `Components::in_record_folder` is the Perl form of `lib/paths.sh`'s `in_record_folder`.
- `bash tests/all.sh --since 67cd2bd`, on the finished work merged with `feat/monorepo-support` at 67cd2bd: all 8 selected suites pass, `drift-check.test.sh` with 609 passed, 0 failed. It took 1012 s, over its budget, with other work running.
- **After the branch review.** A `test:` path may leave its folder with `../`, as long as it stays in the repo; one that leaves the repo is reported as written. Area `Paths` stay confined to the Component. The drift check's test for whether a commit can change a trace also looks for a changed file's name when a Verification uses `../`. Red, then green: the `dotdot:` cases of the trace check suite and `component: trace: a Verification path that leaves its Component is checked` in the drift check suite.
