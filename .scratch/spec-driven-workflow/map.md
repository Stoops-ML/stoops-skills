# Map: Spec-driven workflow for stoops-skills

Label: wayfinder:map

## Destination

A **Spec** (in `.scratch/spec-driven-workflow/spec.md`, written with `/to-spec`) for a stoops-skills Claude Code plugin that sits on top of mattpocock-skills. It should be ready for `/to-tickets` and covers four parts: the spec-driven workflow (each ticket updates the **Requirements** first, then the code), a conform skill for existing repos, a what's-next skill, and a user guide with a mermaid diagram.

## Notes

- Domain: Claude Code skills, plugins and hooks, layered on mattpocock-skills 1.3.1 (`~/.claude/plugins/cache/claude-plugins-official/mattpocock-skills/1.3.1/skills/`).
- Vocabulary: `GLOSSARY.md` (Spec vs Requirements, Requirement ID, Legacy ID). Grilling tickets call the Skill tool for `grilling` and `domain-modeling`.
- Audience: mainly the author, but written so others can install it. The guide assumes the reader knows Claude Code but not Matt's skills.
- No git remote yet, so research branches stay local.

### Settled while charting

- Stoops-skills is a separate Claude Code plugin installed next to mattpocock-skills. It doesn't fork Matt's skills.
- Enforcement steers Matt's skills through convention docs first (`docs/agents/*.md`, `CLAUDE.md`). We write wrapper skills only where those docs aren't enough.
- Requirements live in `docs/requirements/<area>.md`, with an index at `docs/requirements/README.md`.
- Each requirement has a Requirement ID `req-xxx-nnn` (`xxx` = three-letter area code, `nnn` = zero-padded number). Tests written by `/tdd` include the ID in their names.
- Drift check: a Claude Code hook on `git commit` that blocks commits made by Claude when they change source files without touching `docs/requirements/`. It has a path allowlist (tests, lockfiles, config) and a `Requirements: unchanged — <reason>` trailer to get past it. `/code-review` checks that the reason is true. Human commits are never checked.
- Conform: asks the user to run `/setup-matt-pocock-skills` first if it hasn't been (Claude can't start it), installs the conventions, then drafts Requirements from the code and tests, one area at a time for the user to review. Existing IDs in another format get a new Requirement ID, with the old one kept as a Legacy ID alias.
- What's-next: reads both the repo (specs, ticket `Status:` lines, git) and the conversation. Either the user or Claude can invoke it. There's no Stop hook.
- Requirements follow common requirements-engineering practice, at a lightweight level by default: EARS-style "shall" statements with ID, rationale, verification method and status. Priority, source, stakeholder, FR/NFR typing and a traceability matrix are optional, per repo. The research ticket "Requirements engineering practice" (08) compares the standards and recommends the exact subset.
- Each requirement has a status the workflow moves along: proposed → approved → implemented → retired (*verified* was dropped by "Requirements file format"). Retired requirements stay in the file and their IDs are never reused. Which skill sets each status: see "How a ticket carries the requirements-first step".
- Guide: the repo `README.md`. One mermaid flowchart of the full idea → ship flow (Matt's main flow and on-ramps plus our additions, with the Requirements step highlighted), and a section on conforming an existing repo. Matt's standalone skills get a link to his docs.

## Decisions so far

<!-- one line per closed ticket -->

- [How Matt's skills read repo conventions](issues/01-how-matts-skills-read-conventions.md): the rules reach Matt's skills through `CLAUDE.md` (in our own section), `CODING_STANDARDS.md` (where `/code-review` finds them) and the ticket text, not `docs/agents/*.md`. `/to-tickets` may need a wrapper. Most of Matt's skills can only be started by the user.
- [Claude Code plugin and hook mechanics](issues/02-plugin-and-hook-mechanics.md): the drift hook must cover `Bash|PowerShell`, set `onFailure: "block"`, parse the command itself, and can't see unstaged files or editor messages at PreToolUse time. With no node/python/jq here, bash plus perl is the portable choice. Depending on Matt's plugin needs `allowCrossMarketplaceDependenciesOn`.
- [Requirements engineering practice](issues/08-requirements-engineering-practice.md): the lightweight default holds, but the sources argue for a pass criterion on verification and for tracing each requirement to its source by default. They also split lifecycle status from verification status, which our single status list doesn't. Open points go to "Requirements file format".
- [Requirements file format](issues/03-requirements-file-format.md): one `###` heading per requirement (`req-xxx-nnn: title`), a "shall" statement (EARS recommended, not enforced), then Status, Rationale, Verification (method + pass criterion), Source (required, append-only), and Legacy ID if one exists. Status is lifecycle only (proposed/approved/implemented/retired), and verification is checked, never stored. The README holds the area-code registry and turns optional attributes on.
- [How a ticket carries the requirements-first step](issues/04-ticket-carries-requirements-step.md): the Spec writes new requirements as *proposed* (IDs allocated there) and lists Add/Change/Retire in a `## Requirements changes` section. The ticket's first acceptance criterion sets them *approved*, and they land *implemented* in the same commit as the code. The rules go in a stoops `CLAUDE.md` section, the format in `docs/requirements/README.md`, and the review checks in `CODING_STANDARDS.md`. No wrappers unless the trial (09) fails.
- [Drift check rules](issues/05-drift-check-rules.md): the hook stays mechanical. It is bash plus perl, runs only where `docs/requirements/README.md` exists, and checks only `git commit`. Non-exempt files need an area-file change or a `Requirements: unchanged — <reason>` trailer, and a repo extends the exempt list in `docs/requirements/.drift-ignore`. Commits it can't see are denied with a fix. Status and truth checks live in a `## Requirements` section of `CODING_STANDARDS.md`.
- [Conform skill flow](issues/06-conform-skill-flow.md): the user approves the areas (with their paths) first, then conform installs the conventions and README in one commit, so the drift hook switches on while pending areas sit in `.drift-ignore`. Each area is drafted from the code, reviewed and committed on its own, with state tracked in `.scratch/conform/progress.md`. Code wins over docs; conflicts and untested behaviour become `needs-triage` issues. Existing tests keep their names (amends 05's check 4). Re-runs resume, or only upgrade the conventions once every area is done.
- [What's-next decision table](issues/07-whats-next-decision-table.md): one recommendation, never alternatives, from a 20-rule table where the first match wins. Facts come from the repo or the conversation; conversation facts are lost on `/clear`, and that's accepted. Conflicts between the two show as a warning. Bugs rank just below setup; `/retro` then `/clear` close a build; `/ask-matt` when nothing is in flight.
- [Trial Matt's spec and ticket skills against the convention](issues/09-trial-matts-skills-against-convention.md): both `/to-spec` and `/to-tickets` followed the convention from `CLAUDE.md` alone, so there are no wrapper skills. Three amendments to 04's `CLAUDE.md` rules: name the skill each rule applies to (a grilling session tried to write the Spec), keep the Verification method with `TBD`, require one "shall" per requirement, and allow IDs anywhere in a ticket.
- [User guide outline and diagram](issues/10-user-guide-outline-and-diagram.md): six sections (install placeholder, flow, requirements-first step, conform, what's-next, Matt's other skills). The flowchart is coarse rather than mirroring the what's-next table. `/to-spec` → `/to-tickets` → `/implement` sit in a highlighted "Requirements first" band, `/triage` and `/diagnosing-bugs` join at `/implement`, and `/whats-next` is a side note.
- [Plugin distribution](issues/11-plugin-distribution.md): the plugin is `stoops-skills`, and the skills keep their short names `/conform` and `/whats-next`. This repo is its own marketplace. Matt's plugin is an unversioned dependency with the cross-marketplace allowlist, and the README says "tested with 1.3.1". The semver plugin version is separate from the conventions format version (`vN`), and only a format change makes `/conform` upgrade a repo (amends 06).

## Not yet specified

## Out of scope

- Multi-context repos (how Requirements areas relate to `GLOSSARY-MAP.md` contexts, and whether each context gets its own `docs/requirements/`): the first version targets single-context repos. Multi-context support is a separate effort.
- Requirement layers (separate stakeholder needs from system requirements): the lightweight default already lets a Spec's user stories act as the needs layer, and `Source:` traces each requirement to its Spec. A formal split goes past that default.
- Generating a traceability matrix: it's already an optional per-repo attribute, and Requirement IDs in Specs, tickets and test names make it possible to build later. Who generates it is a feature for after the first version.

- Rewriting existing tests to Requirement IDs during conform: rewriting tests across a whole repo is a separate job, and tests move to the new IDs as they're touched.
- Forking or editing mattpocock-skills: the plugin works on top of it so Matt's updates keep arriving.
- A git pre-commit hook for human commits: drift comes from agents, and human refactors shouldn't be slowed down.
