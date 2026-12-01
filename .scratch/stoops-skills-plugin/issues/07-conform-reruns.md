# 07: `/conform`: re-runs (resume and upgrade)

**What to build:** Running `/conform` again does the right thing for where the repo is.

- In a partly conformed repo, it refreshes the conventions, reports progress (Areas reviewed, gap count) and continues with the next pending Area. Pending Areas can still be split, merged or extended; reviewed Areas stay as they are.
- In a fully conformed repo, it only upgrades the conventions, and only when the repo's conventions format version is behind the plugin's. It never overwrites the user's `CODING_STANDARDS.md` section.

Spec: `.scratch/spec-driven-workflow/spec.md` (`/conform` skill § Re-runs; Where the rules live § upgrade behaviour; Plugin and packaging § versions; user stories 83–86).

**Blocked by:** 06 (`/conform`: draft and review one Area)

**Status:** ready-for-agent

- [ ] Partly conformed: it replaces the `CLAUDE.md` section between its markers, reports progress from `progress.md`, and continues with the next pending Area in the agreed order
- [ ] On a re-run, pending Areas can be split, merged or extended (including their paths in the pending block and the area table), and reviewed Areas are left unchanged
- [ ] Fully conformed (the README exists and every Area is reviewed, or there is no progress file): with an equal format version it changes nothing and says so
- [ ] Fully conformed with an older format version, it:
  - replaces the README format part and bumps its marker
  - replaces the `CLAUDE.md` section
  - leaves the area table and `## Conventions` untouched
- [ ] When the format version changed, it shows a diff for `CODING_STANDARDS.md` `## Requirements` and asks before changing it, and never overwrites it silently
- [ ] There is no coverage sweep on a fully conformed repo
- [ ] Scripted trial: in the scratch repo from 06, re-run partly conformed (resume, including one split of a pending Area), then fully conformed at the same version, then with the plugin's format version bumped. The output is compared against the spec
