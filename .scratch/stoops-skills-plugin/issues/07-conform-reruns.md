# 07: `/conform`: re-runs (resume and upgrade)

**What to build:** Running `/conform` again does the right thing for where the repo is.

- In a partly conformed repo, it refreshes the conventions, reports progress (Areas reviewed, gap count) and continues with the next pending Area. Pending Areas can still be split, merged or extended; reviewed Areas stay as they are.
- In a fully conformed repo, it only upgrades the conventions, and only when the repo's conventions format version is behind the plugin's. It never overwrites the user's `CODING_STANDARDS.md` section.

Spec: `.scratch/spec-driven-workflow/spec.md` (`/conform` skill § Re-runs; Where the rules live § upgrade behaviour; Plugin and packaging § versions; user stories 83–86).

**Blocked by:** 06 (`/conform`: draft and review one Area)

**Status:** ready-for-agent

- [x] Partly conformed: it replaces the `CLAUDE.md` section between its markers, reports progress from `progress.md`, and continues with the next pending Area in the agreed order
- [x] On a re-run, pending Areas can be split, merged or extended (including their paths in the pending block and the area table), and reviewed Areas are left unchanged
- [x] Fully conformed (the README exists and every Area is reviewed, or there is no progress file): with an equal format version it changes nothing and says so
- [x] Fully conformed with an older format version, it:
  - replaces the README format part and bumps its marker
  - replaces the `CLAUDE.md` section
  - leaves the area table and `## Conventions` untouched
- [x] When the format version changed, it shows a diff for `CODING_STANDARDS.md` `## Requirements` and asks before changing it, and never overwrites it silently
- [x] There is no coverage sweep on a fully conformed repo
- [x] Scripted trial: in the scratch repo from 06, re-run partly conformed (resume, including one split of a pending Area), then fully conformed at the same version, then with the plugin's format version bumped. The output is compared against the spec

## Trial notes

Followed `skills/conform/SKILL.md` + `rerun.md` by hand in a scratch repo (`../stoops-trial-07`, built by `tests/conform-trial-setup.sh`), since a nested `claude -p` run isn't available in auto mode.

- Partly conformed (aut reviewed, bil and cfg pending): section replaced between markers; pending `bil` split into `bil` and `ref` across `progress.md`, the README table and the pending block in `.drift-ignore`. The drift check then stayed quiet for both billing files and still blocked `src/auth/`.
- Fully conformed, same version (v1 = v1): nothing to change, no commit.
- Format bumped (v2 in a temp copy of the template): only the README format span changed (marker and rule line); area table and `## Conventions` byte-identical.
- Not exercised end to end: the `CODING_STANDARDS.md` diff-and-ask step (prompt text only).
