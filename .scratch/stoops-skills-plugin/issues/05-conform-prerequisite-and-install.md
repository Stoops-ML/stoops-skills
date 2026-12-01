# 05: `/conform`: prerequisite and install commit

**What to build:** Running `/conform` in an existing repo where Matt's setup has been run takes the user through proposing Areas, `.drift-ignore` patterns and Legacy ID patterns. It then installs the conventions in one commit, which switches the drift check on. If Matt's setup hasn't been run, `/conform` says to run `/setup-matt-pocock-skills` and then `/conform` again, and does nothing else. Area drafting comes in 06.

The test for "has Matt's setup run" (his `CLAUDE.md` section and `docs/agents/issue-tracker.md`) is written once, as a shared definition, so `/whats-next` (09) can reuse it.

Spec: `.scratch/spec-driven-workflow/spec.md` (`/conform` skill § Prerequisite, New repo flow steps 1–4, Progress file; Where the rules live; Requirements file format; Review rules; user stories 64–72, 82).

**Blocked by:** 01 (Plugin skeleton and single-plugin marketplace), 03 (Drift check: exempt patterns and `.drift-ignore`)

**Status:** ready-for-agent

- [ ] Without Matt's setup, `/conform` tells the user to run `/setup-matt-pocock-skills` and then `/conform` again, writes nothing, and never writes Matt's docs
- [ ] The setup-detection signals are defined in one place in the plugin, so both skills can use them
- [ ] It proposes Areas (code, name, one-line scope, source paths) from the module layout, `GLOSSARY.md` and test grouping. Every non-exempt source path is in exactly one Area or explicitly ignored. The user edits and approves before anything is written
- [ ] It proposes commented `.drift-ignore` patterns for generated code, vendored directories, fixtures and tracked build output. Only approved patterns are written
- [ ] It scans tests, docs and code comments for ID-shaped tokens, shows the patterns with examples, and records the ones the user confirms as Legacy ID patterns. Commit messages and tracker references are skipped
- [ ] One commit installs:
  - the `CLAUDE.md` section between `<!-- stoops-skills:requirements -->` markers, under about 15 lines, with the five rules from the spec
  - `docs/requirements/README.md` with the format part between `<!-- stoops-skills:format vN -->` markers, the area table of all approved Areas, and `## Conventions`
  - `CODING_STANDARDS.md` `## Requirements` with the spec's text, created only if missing
  - `.drift-ignore` with the approved patterns plus a `# conform: pending areas` block of every unreviewed Area's paths
- [ ] It writes `.scratch/conform/progress.md` with the Areas (paths, state `pending`), the suggested order (core, well-tested Areas first), the confirmed Legacy ID patterns and open items
- [ ] After the install commit, the drift check is active: Claude committing a change to a source file in an Area that is not pending is blocked, and a change in a pending Area is not
- [ ] Scripted trial: a small scratch repo (a few modules, tests, a stale doc, a few legacy IDs) is run through prerequisite-missing, then propose and install. The output is compared against the spec, and findings are noted in this ticket
