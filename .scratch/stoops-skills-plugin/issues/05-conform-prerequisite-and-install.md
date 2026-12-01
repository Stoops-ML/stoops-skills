# 05: `/conform`: prerequisite and install commit

**What to build:** Running `/conform` in an existing repo where Matt's setup has been run takes the user through proposing Areas, `.drift-ignore` patterns and Legacy ID patterns. It then installs the conventions in one commit, which switches the drift check on. If Matt's setup hasn't been run, `/conform` says to run `/setup-matt-pocock-skills` and then `/conform` again, and does nothing else. Area drafting comes in 06.

The test for "has Matt's setup run" (his `CLAUDE.md` section and `docs/agents/issue-tracker.md`) is written once, as a shared definition, so `/whats-next` (09) can reuse it.

Spec: `.scratch/spec-driven-workflow/spec.md` (`/conform` skill § Prerequisite, New repo flow steps 1–4, Progress file; Where the rules live; Requirements file format; Review rules; user stories 64–72, 82).

**Blocked by:** 01 (Plugin skeleton and single-plugin marketplace), 03 (Drift check: exempt patterns and `.drift-ignore`)

**Status:** resolved

- [x] Without Matt's setup, `/conform` tells the user to run `/setup-matt-pocock-skills` and then `/conform` again, writes nothing, and never writes Matt's docs
- [x] The setup-detection signals are defined in one place in the plugin, so both skills can use them (`references/matt-setup.md`)
- [x] It proposes Areas (code, name, one-line scope, source paths) from the module layout, `GLOSSARY.md` and test grouping. Every non-exempt source path is in exactly one Area or explicitly ignored. The user edits and approves before anything is written
- [x] It proposes commented `.drift-ignore` patterns for generated code, vendored directories, fixtures and tracked build output. Only approved patterns are written
- [x] It scans tests, docs and code comments for ID-shaped tokens, shows the patterns with examples, and records the ones the user confirms as Legacy ID patterns. Commit messages and tracker references are skipped
- [x] One commit installs:
  - the `CLAUDE.md` section between `<!-- stoops-skills:requirements -->` markers, under about 15 lines, with the five rules from the spec
  - `docs/requirements/README.md` with the format part between `<!-- stoops-skills:format vN -->` markers, the area table of all approved Areas, and `## Conventions`
  - `CODING_STANDARDS.md` `## Requirements` with the spec's text, created only if missing
  - `.drift-ignore` with the approved patterns plus a `# conform: pending areas` block of every unreviewed Area's paths
- [x] It writes `.scratch/conform/progress.md` with the Areas (paths, state `pending`), the suggested order (core, well-tested Areas first), the confirmed Legacy ID patterns and open items
- [x] After the install commit, the drift check is active: Claude committing a change to a source file in an Area that is not pending is blocked, and a change in a pending Area is not
- [x] Scripted trial: a small scratch repo (a few modules, tests, a stale doc, a few legacy IDs) is run through prerequisite-missing, then propose and install. The output is compared against the spec, and findings are noted in this ticket

**Notes from implementation:**

- Shared files live at the plugin root: `references/matt-setup.md` (the two setup signals: a `## Agent skills` line in `CLAUDE.md`, or `AGENTS.md` when there's no `CLAUDE.md`, plus `docs/agents/issue-tracker.md`) and `templates/` (the `CLAUDE.md` section, README, `CODING_STANDARDS.md` text). The stoops section goes into whichever file holds Matt's section.
- Closing markers are `<!-- /stoops-skills:requirements -->` and `<!-- /stoops-skills:format -->`; the spec only named the opening ones.
- The pending block in `.drift-ignore` runs to the end of the file, with a `# <code>: <name>` comment per Area, so ticket 06 can remove one Area's lines.
- If `docs/requirements/README.md` already exists, `/conform` stops and says re-runs aren't built (ticket 07). It also stops if files it would write have uncommitted changes.
- Scripted trial (`stoops-trial-conform` and `-nosetup` next to this repo, run with `claude -p` reading the SKILL.md directly, since the user's skill-gate hook blocks a nested `/stoops-skills:conform`; proposals auto-approved):
  - No setup: named both missing signals, said to run `/setup-matt-pocock-skills`, wrote nothing.
  - With setup: three Areas, `/dist/` and `/vendor/` ignored, three Legacy ID patterns, one commit of five files, no leftover `{{` placeholders. Matches the spec.
  - Hook against the result: a source change in a pending Area passes; after removing `aut` from the pending block, a change in `aut` is denied (message 1) and one in still-pending `bil` passes.
- Finding: `.scratch/` was tracked in the trial repo, so `progress.md` was committed. The skill tells the user when `.scratch/` is ignored.
