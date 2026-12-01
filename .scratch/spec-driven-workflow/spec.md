# Spec: Spec-driven workflow for stoops-skills

Status: ready-for-agent

Source map: `.scratch/spec-driven-workflow/map.md` (decisions in tickets 01–11 under `issues/`).

## Problem Statement

I build software with Claude Code and Matt Pocock's skills (mattpocock-skills 1.3.1). They take an idea through grilling, a Spec, tickets, implementation and review well, but a Spec is a one-off: once a feature ships, nothing describes what the system does *now*. Behaviour lives only in the code and in a trail of stale Specs, so Claude and I can't check a change against an agreed description, and there's no signal when the code drifts away from what we meant it to do.

Agents make this worse. Claude commits behaviour changes quickly, and nothing in the flow asks it to update a description of the behaviour first. My existing repos have no such description at all, and bringing one in by hand is a large job. On top of that, the flow has around twenty skills and on-ramps, several of which only I can start, and in a fresh session it's easy to lose track of which one comes next.

## Solution

A Claude Code plugin, `stoops-skills`, installed next to mattpocock-skills (never a fork of it), that adds a **Requirements-first** layer to Matt's flow:

- Each repo keeps living **Requirements**: one file per **Area** under `docs/requirements/`, each requirement a "shall" statement with a stable **Requirement ID** (`req-xxx-nnn`), a **Requirement status** (proposed → approved → implemented → retired), a rationale, a verification method with a **Pass criterion**, and a source.
- The existing skills carry the step through conventions they already read, not wrappers: a stoops-owned section in `CLAUDE.md` tells `/to-spec` to propose requirements and `/to-tickets` to open every ticket with a requirements-first acceptance criterion; `/implement` follows the ticket; `/code-review` checks the Requirements through a `## Requirements` section of `CODING_STANDARDS.md`.
- A mechanical **drift check** hook blocks commits made by Claude that change source files without touching a Requirements area file, unless the commit says why behaviour is unchanged. Human commits are never checked.
- `/conform` brings an existing repo onto the workflow: it installs the conventions, then drafts Requirements from the code, one Area at a time, for me to review.
- `/whats-next` recommends the single next step, from the repo and the conversation.
- The repo `README.md` is the user guide, with one mermaid flowchart of the whole idea → ship flow.

## User Stories

### Installing the plugin

1. As a Claude Code user, I want to install stoops-skills with `/plugin marketplace add` and `/plugin install stoops-skills@stoops-skills`, so that I get the plugin with the standard plugin commands.
2. As a Claude Code user, I want installing stoops-skills to pull in mattpocock-skills automatically, so that I don't have to remember the dependency.
3. As a developer of the plugin, I want to load it from a local path or with `claude --plugin-dir`, so that I can work on it before a remote exists.
4. As a user, I want the skills invocable as `/conform` and `/whats-next` (short forms of `/stoops-skills:conform` and `/stoops-skills:whats-next`), so that the names are short and don't clash with Matt's skills.
5. As a user, I want the README to state which mattpocock-skills version stoops-skills was tested with, so that I know what to expect if Matt's plugin moves on.
6. As a user, I want Matt's updates to keep arriving, so that stoops-skills never pins me to an old version of his skills.

### Requirements and their format

7. As a developer, I want each Area's Requirements in its own file under `docs/requirements/`, so that I can read what one part of the system does in one place.
8. As a developer, I want `docs/requirements/README.md` to hold the area table (code, area, file, one-line scope) as the only registry, so that Requirement IDs and area codes are allocated in one place.
9. As a developer, I want every requirement to have a Requirement ID `req-xxx-nnn`, so that Specs, tickets, tests and reviews can point at it unambiguously.
10. As a developer, I want the requirement's type never to appear in its ID, so that reclassifying a requirement doesn't change its ID.
11. As a developer, I want each requirement written as exactly one "shall" statement, so that each one describes a single checkable behaviour.
12. As a developer, I want EARS patterns recommended but not enforced, so that statements read consistently without a linter fighting me.
13. As a developer, I want every requirement to carry a rationale, so that a future reader knows why the behaviour exists before changing it.
14. As a developer, I want every requirement to name a verification method (test, inspection, analysis, demonstration) and a pass criterion, so that it's clear how to show it's met.
15. As a developer, I want a `test` pass criterion to name the test file and case, with the Requirement ID in the case name, so that I can find the test for any requirement by searching for its ID.
16. As a developer, I want `TBD` allowed as the pass criterion while a requirement is proposed or approved, so that I can write requirements before their tests exist.
17. As a developer, I want each requirement's Source to list, append-only, the Specs or issues that introduced or changed it, so that every requirement traces back to why it exists and keeps a short change history.
18. As a developer, I want whether a requirement is verified to be checked, never stored, so that the Requirements can't claim a test passes when it no longer does.
19. As a developer, I want retired requirements to stay in place, struck through with a reason, and their IDs never reused, so that old references still resolve and history isn't lost.
20. As a developer, I want each requirement to live in exactly one home Area, with other Areas mentioning it only by ID, so that no requirement is copied and then diverges.
21. As a developer, I want requirements in a flat list in ID order, not grouped by status or type, so that a status change doesn't move text around in diffs.
22. As a developer, I want to switch on optional attributes (priority, stakeholder, FR/NFR type) per repo in the README's Conventions section, so that teams who need them can have them without burdening everyone else.
23. As a developer, I want an optional attribute that's switched on to be required on every non-retired requirement, so that the attribute is consistent across the repo.

### The requirements-first step through Matt's flow

24. As a developer, I want `/to-spec` to write each new requirement into its area file as *proposed*, with a real Requirement ID, so that IDs are allocated once and parallel ticket branches can't collide.
25. As a developer, I want `/to-spec` to add a `## Requirements changes` section (Add / Change / Retire) after Implementation Decisions, so that a Spec says exactly which requirements it affects.
26. As a developer, I want every behaviour-changing user story or decision in a Spec to map to a Requirements change or to "no Requirements change", so that nothing slips through unrecorded.
27. As a developer, I want changes and retirements of existing requirements to stay in the Spec until a ticket lands them, so that the area files keep describing current behaviour.
28. As a developer, I want `/to-spec` to keep the verification method with `TBD` as the criterion (`test: TBD`), so that the method isn't lost while the test is unwritten.
29. As a developer, I want `/to-spec` to split error or rejection behaviour into its own requirement, so that statements don't become compound.
30. As a developer, I want `/to-tickets` to open every ticket with a "Requirements first" acceptance criterion naming the requirements it adds, changes or retires (or "no change — <reason>"), so that `/implement` updates the Requirements before writing code.
31. As a developer, I want Requirement IDs allowed anywhere in a ticket, so that tickets can refer to the requirement a test or change is about.
32. As a developer, I want the ticket's first step to set its requirements *approved*, so that the wording is finalised against the design before tests are written.
33. As a developer, I want work that doesn't come from a Spec (a `/triage` ticket, a bug fix) to write its requirement straight in as *approved*, so that small fixes don't need a Spec to stay traceable.
34. As a developer, I want the order inside a ticket to be requirement, then tests named with its ID, then code, so that the Requirements lead the code.
35. As a developer, I want a requirement to become *implemented* in the same commit as the code that lands it, with any `TBD` pass criterion filled in, so that each commit is self-consistent.
36. As a developer, I want a multi-commit ticket to carry the requirement as *approved* in its first commit, use the unchanged trailer in the middle, and set *implemented* in its last, so that long tickets still pass the drift check commit by commit.
37. As a developer, I want retiring a requirement to happen in the same commit as removing its behaviour, deleting tests that carry its ID, so that code, tests and Requirements leave together.
38. As a developer, I want whoever edits a requirement to append the Spec path (or the ticket path when there's no Spec) to its Source, so that the trace is kept without duplicate entries.
39. As a developer, I want the rules in a short stoops-owned `CLAUDE.md` section, separate from Matt's setup section, so that re-running `/setup-matt-pocock-skills` never overwrites them.
40. As a developer, I want the `CLAUDE.md` rules to name the skill each applies to, so that a grilling session leaves writing the Spec and tickets to `/to-spec` and `/to-tickets`.
41. As a developer, I want `/tdd` to name tests with the Requirement ID, so that tests trace to requirements by name.

### Drift check

42. As a developer, I want a commit by Claude that stages a non-exempt file to be blocked unless it also changes a Requirements area file, so that behaviour can't change without its description changing too.
43. As a developer, I want to get past the check with a `Requirements: unchanged — <reason>` trailer of at least three words, so that refactors and plumbing changes aren't blocked.
44. As a developer, I want `-` or `--` accepted in place of the em dash, so that I don't have to type a special character.
45. As a developer, I want the trailer recognised only in the message's final trailer block, so that a stray mention in the body doesn't count.
46. As a developer, I want tests, lockfiles, docs, `.scratch/` and repo plumbing exempt by default, so that commits that can't change behaviour aren't blocked.
47. As a developer, I want manifests such as `package.json` and `pyproject.toml` not exempt, so that dependency and script changes get a Requirements check.
48. As a developer, I want to add exempt patterns in `docs/requirements/.drift-ignore` (gitignore syntax) on top of the defaults, so that generated code and vendored files don't trigger the check.
49. As a developer, I want the hook active only where `docs/requirements/README.md` exists, so that it never interferes in repos that haven't adopted the workflow.
50. As a developer, I want only `git commit` checked, not merge, rebase, cherry-pick or revert, so that replaying already-checked commits isn't blocked.
51. As a developer, I want commits the hook can't fully see (`git add … && git commit` in one command, `commit -a`, `commit <paths>`, editor commits) denied with the fix in the message, so that the check can't be bypassed by accident.
52. As a developer, I want `-F`, `-C` and `--amend` handled correctly, so that the check reads the right message and the right diff.
53. As a developer, I want deny messages that list at most two files and say exactly what to do, so that Claude can fix the commit in one try.
54. As a developer, I want the hook to block if it crashes or times out, so that a broken hook never silently lets drift through.
55. As a developer, I want the hook to work on Windows with Git Bash and no node, python or jq, so that it runs on the machines I actually use.
56. As a developer, I want my own commits never checked, so that human refactors aren't slowed down.

### Review

57. As a developer, I want `/code-review` to read full commit messages in the range, so that it sees the Requirements trailers.
58. As a developer, I want `/code-review` to flag an "unchanged" commit whose diff changes described behaviour or adds uncovered observable behaviour, so that the trailer can't be used to hide drift.
59. As a developer, I want `/code-review` to check each behaviour change against the matching requirement in the right area file, so that the drift check's "any area file" rule is backed by judgement.
60. As a developer, I want `/code-review` to flag code landing for a *proposed* requirement, an *approved* requirement not *implemented* by the end of the range, an *implemented* `test` requirement with no test carrying its ID, and an *implemented* requirement still saying `TBD`, so that statuses stay honest.
61. As a developer, I want `/code-review` to flag missing "shall", compound statements and missing or restated rationales in touched area files, so that requirement quality doesn't decay.
62. As a developer, I want `/code-review` to check each touched area file for contradictions, duplicates and unspecified failure behaviour, so that the set stays coherent.
63. As a developer, I want the review rules in a `## Requirements` section of `CODING_STANDARDS.md` that I own, so that I can tune them and setup never rewrites them.

### Conforming an existing repo

64. As a developer with an existing repo, I want `/conform` to tell me to run `/setup-matt-pocock-skills` first if it hasn't been run, and do nothing else, so that Matt's conventions are in place before ours.
65. As a developer, I want `/conform` to propose Areas (code, name, scope, source paths) from the module layout, glossary and test grouping, so that I start from a sensible split.
66. As a developer, I want every non-exempt source path to belong to exactly one Area or be explicitly ignored, so that nothing is left uncovered by accident.
67. As a developer, I want to edit and approve the Area list before any drafting, so that the structure is mine.
68. As a developer, I want `/conform` to detect generated code, vendored directories, fixtures and tracked build output and propose `.drift-ignore` patterns with comments, so that the drift check doesn't fire on them.
69. As a developer, I want `/conform` to find ID-shaped tokens in tests, docs and comments and ask which are requirement IDs, so that existing IDs become Legacy IDs rather than being lost.
70. As a developer, I want `/conform` to install the `CLAUDE.md` section, README, `CODING_STANDARDS.md` section and `.drift-ignore` in one commit, so that adopting the workflow is one reviewable change.
71. As a developer, I want Areas not yet reviewed listed in a pending block of `.drift-ignore`, so that the drift check protects reviewed Areas straight away and never blocks work in pending ones.
72. As a developer, I want `/conform` to suggest an order (core, well-tested Areas first) that I can change, so that the most valuable Requirements arrive first.
73. As a developer, I want `/conform` to draft each Area from the code, tests and docs with every requirement *proposed*, and run the whole-set checks, so that I review a coherent draft.
74. As a developer, I want the code to win when drafting, so that Requirements describe what the system does now, not what someone once intended.
75. As a developer, I want conflicts between code and docs or tests shown in review, stale docs put on a cleanup list, and suspected bugs filed as `needs-triage` issues, so that disagreements are surfaced without being written into Requirements.
76. As a developer, I want approved requirements with a covering test set *implemented* with that test as the pass criterion, and those without set *approved* with `test: TBD` and listed as verification gaps, so that the status reflects the evidence.
77. As a developer, I want requirements with an unknown rationale left *proposed* with `Rationale: unknown (derived from code)`, so that guessed reasons never pass as real ones.
78. As a developer, I want a requirement to carry several Legacy IDs and one Legacy ID to split across several requirements, so that messy old ID schemes still map cleanly.
79. As a developer, I want each reviewed Area committed on its own, together with removing its paths from the pending block, so that the history shows Areas arriving one by one.
80. As a developer, I want verification gaps filed as one `needs-triage` issue per Area, so that missing tests become tracked work.
81. As a developer, I want my existing tests to keep their names, with the pass criterion naming them as they are, so that conform doesn't rewrite my test suite.
82. As a developer, I want `/conform` to track progress in `.scratch/conform/progress.md` (areas and their states, order, Legacy ID patterns, open items), so that a later session can resume.
83. As a developer, I want re-running `/conform` on a partly conformed repo to refresh the conventions, report progress and continue with the next pending Area, so that conforming can span many sessions.
84. As a developer, I want pending Areas still splittable, mergeable or extendable on a re-run, while reviewed Areas stay as they are, so that I can correct the plan as I learn the code.
85. As a developer, I want re-running `/conform` on a fully conformed repo only to upgrade the conventions, and only when the repo's conventions format version is behind the plugin's, so that plugin updates that don't change conventions need nothing from me.
86. As a developer, I want `/conform` never to overwrite my `CODING_STANDARDS.md` section but to show a diff and ask when the format version changed, so that my edits to review rules survive upgrades.

### What's next

87. As a developer, I want `/whats-next` to recommend exactly one step, with a one-line reason, so that I don't have to weigh options.
88. As a developer, I want `/whats-next` to say whether I or Claude must start the step, so that I know when to type a command Claude can't run.
89. As a developer, I want `/whats-next` to use both the repo (setup, conform state, ticket `Status:` lines, Specs, maps, issues, `TBD` criteria, branch vs main, remote) and the conversation, so that its answer fits where I actually am.
90. As a developer, I want a bug I'm describing to rank just below setup and conform-resume, so that broken things get diagnosed before new work.
91. As a developer, I want in-flight work (a claimed ticket, an unreviewed branch) to rank above starting new work, so that I finish what I started.
92. As a developer, I want `/retro` suggested after a build and `/clear` after `/retro`, so that each build closes cleanly.
93. As a developer, I want `/ask-matt` suggested when nothing is in flight, so that I always get a useful answer.
94. As a developer, I want a warning when the repo and the conversation disagree, so that conflicts aren't settled silently.
95. As a user or as Claude, I want either of us to be able to invoke `/whats-next`, so that Claude can suggest the next step at the end of its own work.

### User guide

96. As someone who knows Claude Code but not Matt's skills, I want a README that explains the whole flow, so that I can adopt stoops-skills without reading Matt's docs first.
97. As a reader, I want one mermaid flowchart from setup to ship, with on-ramps and the Requirements-first band highlighted, so that I can see the flow at a glance.
98. As a reader, I want the guide to say which skills only I can start, so that I don't wait for Claude to run them.
99. As a reader, I want a section on the requirements-first step with an example requirement, the status lifecycle, the drift check and the review checks, so that I understand what the plugin enforces and why.
100. As a reader, I want a section on conforming an existing repo in four steps, so that I can adopt the workflow on old code.
101. As a reader, I want a short table of `/whats-next`'s common answers, so that I know what it's for without the full rule table.
102. As a reader, I want Matt's other skills listed with a link to his docs, so that I can find them without the guide duplicating them.

## Implementation Decisions

### Plugin and packaging

- The plugin is named `stoops-skills`. This repo is both the plugin and its own single-plugin marketplace; the marketplace manifest lists the one plugin.
- The plugin manifest declares mattpocock-skills (`mattpocock-skills@claude-plugins-official`) as an unversioned dependency. The marketplace manifest lists `allowCrossMarketplaceDependenciesOn: ["claude-plugins-official"]`; without it the install completes but the plugin fails to load.
- Two versions, kept separate:
  - **Plugin version**: semver, bumped by hand per release.
  - **Conventions format version** (`vN`): appears in a `<!-- stoops-skills:format vN -->` marker in the repo's Requirements README. It changes only when an installed convention changes (the `CLAUDE.md` section, the README format part, or the `CODING_STANDARDS.md` section). A format change implies at least a minor plugin bump, and the release notes tell users to re-run `/conform`.
- Two skills: `conform` and `whats-next`. One hook: the drift check. No wrapper skills around Matt's skills: the trial (ticket 09) showed `/to-spec` and `/to-tickets` follow the convention from `CLAUDE.md` alone.
- Most of Matt's workflow skills are user-only (`disable-model-invocation: true`), so stoops skills never try to start them; they tell the user what to type.

### Where the rules live (the installed conventions)

The rules reach Matt's skills only through files those skills already read: `CLAUDE.md`, `CODING_STANDARDS.md` and ticket text. Matt's skills don't read `docs/agents/*.md` by path, and `/code-review`'s Spec axis won't find area files.

| Convention | Owner | Upgrade behaviour |
|---|---|---|
| `CLAUDE.md` section `## Stoops skills: Requirements`, between `<!-- stoops-skills:requirements -->` markers | stoops | Replaced whole on every conform run |
| `docs/requirements/README.md` format part, between `<!-- stoops-skills:format vN -->` markers | stoops | Replaced on upgrade |
| `docs/requirements/README.md` area table and `## Conventions` | repo | Never touched |
| `CODING_STANDARDS.md` `## Requirements` | user | Created if missing; if the format version changed, diff shown and user asked; never overwritten |
| `docs/requirements/.drift-ignore` | repo | Written by conform from approved patterns |

**`CLAUDE.md` section**: under about 15 lines, separate from Matt's setup section, five rules, one per step:

1. Where Requirements live, with a pointer to the format in the README.
2. When `/to-spec` writes a Spec: write each new requirement into its area file as *proposed* with the next free ID; Verification keeps its method with `TBD` as the criterion (`test: TBD`); one "shall" per requirement, with error or rejection behaviour as its own requirement; add a `## Requirements changes` section (Add / Change / Retire) after Implementation Decisions, mapping every behaviour-changing story or decision to an entry or to "no Requirements change".
3. When `/to-tickets` writes a ticket: its first acceptance criterion is the requirements-first step in one of the two forms below. Requirement IDs may also appear elsewhere in the ticket.
4. When implementing: requirement, then tests named with its ID, then code; set *approved* first and *implemented* (pass criterion filled in) in the commit that lands the code; append the source.
5. The trailer rule: a commit that changes non-exempt files without changing observable behaviour ends with `Requirements: unchanged — <reason>`.

The two forms of the ticket's first criterion:

```
- [ ] Requirements first: req-aut-003 (add: proposed → approved), req-aut-001 (change: new statement per Spec); each set to implemented with its pass criterion filled in, in the commit that lands the code
- [ ] Requirements first: no change — <reason>
```

### Requirements file format

- Area file: a header (area name, code, one-paragraph scope), then `## Requirements`, a flat list in ID order.
- One requirement (format settled in ticket 03):

```markdown
### req-aut-003: Lock after repeated failures

When a user fails sign-in 5 times within 15 minutes, the system shall lock the account for 30 minutes.

- Status: implemented
- Rationale: Slows password guessing without permanent lockouts that need support.
- Verification: test: tests/auth.test.ts "req-aut-003 locks after 5 failures"
- Source: .scratch/login-hardening/spec.md
- Legacy ID: AUTH-12
```

- Attribute order is fixed: Status, Rationale, Verification, Source, Legacy ID (only when one exists, comma-separated if several), then optional attributes the repo has turned on.
- Requirement ID: `req-xxx-nnn`, `xxx` a mnemonic `[a-z]{3}` area code from the README registry, `nnn` zero-padded and unique within the area. Never reused, never encodes type.
- Status is lifecycle only: proposed, approved, implemented, retired. Verified is never stored (ADR 0001).
- Rationale is required in every status. Conform writes `Rationale: unknown (derived from code)`, which keeps a requirement *proposed* until someone writes the reason or confirms it's arbitrary ("historical; no known constraint").
- Verification: method (`test`, `inspection`, `analysis`, `demonstration`) plus pass criterion. `TBD` allowed only before *implemented*.
- Source: required, append-only. Conform writes `conform (derived from code)` or names the doc it drew on.
- Retired: heading becomes `### ~~req-aut-002~~: <title> (retired)` with a `Retired:` attribute giving the reason and the Spec or issue.
- README: area table (code | area | file | one-line scope), retired area codes kept and marked retired; `## Conventions` lists optional attributes, e.g. `Optional attributes: Priority (must/should/could), Type (FR/NFR)`.

### Status through the flow

| Status | Set by | When |
|---|---|---|
| *proposed* | `/to-spec`, or conform | New requirement written into its area file with a real ID |
| *approved* | the ticket's first step; or directly by Spec-less work (a `/triage` ticket, a bug fix) | Wording finalised against the design |
| *implemented* | the ticket, in the commit that lands the code | `TBD` pass criterion must be filled in |
| *retired* | the ticket that removes the behaviour | Same commit as the code removal; tests carrying the ID deleted |

Source: the editor appends the Spec path if there is a Spec, otherwise the ticket path.

### Drift check hook

- A `PreToolUse` hook, matcher `Bash|PowerShell`, `onFailure: "block"` (needs Claude Code v2.1.295 or later). Written in bash, parsing the hook input with the perl and `JSON::PP` that ship with Git Bash. It parses `tool_input.command` itself rather than trusting the `if` filter.
- Mechanical only: paths, trailer and message. It never reads requirement statuses.
- Active only when `docs/requirements/README.md` exists; otherwise passes silently.
- Checks only `git commit`. Passes `merge`, `rebase`, `cherry-pick`, `revert`.
- Rule: a commit that stages at least one non-exempt file must also change an area file (`docs/requirements/*.md` other than `README.md`) or carry the trailer. Any area file counts.
- Default exempt patterns:
  - Tests: `test/`, `tests/`, `__tests__/`, `*.test.*`, `*.spec.*`, `*_test.*`, `test_*.*`.
  - Lockfiles: `*.lock`, `package-lock.json`, `pnpm-lock.yaml`, `uv.lock`, `Cargo.lock`, `go.sum`.
  - Docs: `*.md`, `docs/**`, `.scratch/**`.
  - Plumbing: `.gitignore`, `.gitattributes`, `.editorconfig`, `.github/**`, `.claude/**`, `LICENSE*`.
  - `.drift-ignore` patterns (gitignore syntax) add to these and never replace them.
- Trailer: `Requirements: unchanged — <reason>` in the final trailer block; `-` or `--` accepted for the em dash; reason at least three words.
- Commits it can't fully see are denied: `git add … && git commit` in one command, `commit -a`, `commit <paths>`, and commits with none of `-m`, `-F`, `-C`, `--no-edit` that aren't amends (Claude's Bash tool sets `GIT_EDITOR=true`, so the message can't be read).
- Handled: `-F <file>` reads the file; `-C <commit>` reads that commit's message; `--amend` checks `HEAD~1`..index, using the new message or else HEAD's.
- Deny messages (at most two file names, then "+N more"):
  1. `Drift check: this commit changes source files (src/a.ts, src/b.ts, +3 more) but no Requirements area file in docs/requirements/. Update the affected requirement in this same commit, or, if observable behaviour doesn't change, end the message with the trailer "Requirements: unchanged — <reason>".`
  2. `Drift check can't see what this commit will include. Stage files with git add in a separate command, then run git commit -m "…" with no paths and no -a.`
  3. `Drift check needs the commit message up front. Pass it with -m or -F (or -C / --no-edit).`
  4. `The Requirements trailer must be in the message's final trailer block and give a reason of at least three words: "Requirements: unchanged — <reason>".`
- The hook ships in the plugin and updates with it; it is not part of the conventions format version.

### Review rules (`CODING_STANDARDS.md` `## Requirements`)

Installed by conform, user-owned afterwards. Text as settled in tickets 05 and 06:

```markdown
## Requirements

Requirements in `docs/requirements/` must describe the code as it is. See
`docs/requirements/README.md` for the format. When reviewing a range:

1. Read every commit message in full (`git log --format=full <range>`).
2. For each commit with `Requirements: unchanged — <reason>`, read its diff.
   Flag it if the diff changes behaviour a requirement describes, or adds
   observable behaviour no requirement covers. Refactors, renames and
   performance work with the same observable results are fine.
3. For each commit that changes behaviour, check the matching requirement was
   added, changed or retired in that commit, in the right area file.
4. Status:
   - Flag code that lands for a requirement still *proposed*.
   - Flag a requirement *approved* during the range that isn't *implemented*
     by its end.
   - Flag an *implemented* requirement with verification method "test" when no
     test name contains its Requirement ID, unless its Source is
     `conform (…)` and the named test hasn't been touched in the range.
     Inspection, analysis and demonstration need no test.
   - Flag an *implemented* requirement whose pass criterion is still `TBD`.
5. In each area file the range touches:
   - Per requirement: no "shall", more than one behaviour in one statement,
     missing rationale or one that restates the statement.
   - Across the file: contradictions, duplicates, failure behaviour nobody
     specified.
```

### `/conform` skill

- **Prerequisite**: checks for Matt's setup output (his `CLAUDE.md` section and `docs/agents/issue-tracker.md`). If missing, tells the user to run `/setup-matt-pocock-skills` then `/conform` again, and stops. Never writes Matt's docs.
- **New repo flow**:
  1. Propose Areas (code, name, one-line scope, source paths) from layout, `GLOSSARY.md` and test grouping. Every non-exempt path in exactly one Area or explicitly ignored. User edits and approves.
  2. Propose `.drift-ignore` patterns (generated, vendored, fixtures, tracked build output), each commented. Written on approval.
  3. Scan tests, docs and code comments for ID-shaped tokens (`[A-Z]{2,}-\d+`, `REQ-…`, `FR-…`, `US-…`), show patterns with examples, user confirms which are requirement IDs. Commit messages and tracker references are skipped.
  4. One commit installs: the `CLAUDE.md` section, the README (format plus area table of all approved Areas), the `CODING_STANDARDS.md` section, and `.drift-ignore` with approved patterns plus a `# conform: pending areas` block of every unreviewed Area's paths. The drift hook switches on here.
  5. Per Area, in a suggested order the user can change (one or a few small Areas per session): read code, tests and docs; write the area file all *proposed*; run whole-set checks; mark conflicts. Code wins. Stale docs → cleanup list; suspected bug → requirement follows the code and a `needs-triage` bug issue is filed. On approval: covered by a test → *implemented* with the existing test as pass criterion; uncovered → *approved* with `test: TBD` (or an honest `inspection: <criterion>`) and onto the gap list; unknown rationale → stays *proposed*. Commit the area file and remove its paths from the pending block in the same commit. Gaps become one `needs-triage` issue per Area.
- **Progress file** `.scratch/conform/progress.md`: approved Areas with paths and state (pending / drafted / reviewed), agreed order, confirmed Legacy ID patterns, open items (gaps, conflicts, cleanup list). The path-to-area mapping lives only here. Kept after conform finishes; the user may delete it.
- **Re-runs**: partly conformed → refresh conventions, report state (Areas reviewed, gap count), continue; pending Areas can be split, merged or added; reviewed Areas don't change. Fully conformed (README exists and every Area reviewed, or no progress file) → only upgrade conventions, and only when the repo's format version is behind the plugin's. No coverage sweep.
- Existing tests keep their names; pass criteria name them as they are.

### `/whats-next` skill

- Invocable by user or Claude. No Stop hook.
- Walks an ordered table; the first match wins. Output: one command, a one-line reason, and who starts it. Never alternatives.

| # | When | Recommends | Facts from |
|---|---|---|---|
| 1 | Matt's setup not run | `/setup-matt-pocock-skills` (user) | repo |
| 2 | Conform stopped part-way | `/conform` (resume) | repo |
| 3 | User is describing something broken | `/diagnosing-bugs` | conversation |
| 4 | A ticket is claimed with uncommitted changes | `/implement <that ticket>` | repo |
| 5 | Not conformed | `/conform` | repo |
| 6 | Implementation just finished, or branch ahead of main, and not reviewed in this session | `/code-review` | both |
| 7 | Branch ahead of main and reviewed in this session | `/pr` if there's a remote, else merge to main | both |
| 8 | A build just finished in this session | `/retro` | conversation |
| 9 | `/retro` just ran in this session | `/clear` | conversation |
| 10 | An *implemented* requirement still says `TBD` | fill in the pass criterion | repo |
| 11 | An open question needs a runnable answer | `/prototype` | conversation |
| 12 | A grilling just finished in this session | `/to-spec` | conversation |
| 13 | A Spec has no tickets | `/to-tickets` | repo |
| 14 | A Spec has frontier tickets | `/clear`, then `/implement <first frontier ticket>` (or `/implement-spec`) | repo |
| 15 | A wayfinder map has no open tickets and no Spec | `/to-spec` from the map | repo |
| 16 | A wayfinder map has frontier tickets | `/wayfinder <map>` | repo |
| 17 | `needs-triage` issues exist | `/triage` | repo |
| 18 | User floated a huge, foggy effort | `/wayfinder` (chart) | conversation |
| 19 | User floated a scoped idea | `/grill-with-docs` | conversation |
| 20 | Nothing in flight | `/ask-matt` | — |

- Conversation facts are lost on `/clear`; accepted. There is no review marker, so after `/clear` a branch ahead of main gets `/code-review` again.
- Disagreements between repo and conversation (e.g. conversation says a ticket is done but its `Status:` isn't `resolved`; a grilling just finished while a ticketless Spec exists) are shown as a warning above the recommendation.
- A working prototype of this table exists on branch `prototype/whats-next` (not merged).

### User guide (`README.md`)

Six sections in order:

1. **Install**: marketplace add (GitHub `<owner>/<repo>` form plus local-path form), `/plugin install stoops-skills@stoops-skills`, `claude --plugin-dir` for development; mattpocock-skills is pulled in automatically; "tested with mattpocock-skills 1.3.1".
2. **The flow, idea to ship**: the flowchart, then a short walk-through naming the skill at each step and which ones only the user can start.
3. **The requirements-first step**: Requirements vs Spec and where they live; one example requirement; the status lifecycle and who sets each; a note that the rules live in `CLAUDE.md`, not a skill; the drift check (what it blocks, exempt list, `.drift-ignore`, trailer, human commits never checked); what `/code-review` checks.
4. **Conforming an existing repo**: four steps (user runs `/setup-matt-pocock-skills`; `/conform` and approve Areas; review each Area; re-run to resume or upgrade), plus: code wins, conflicts become `needs-triage` issues, existing tests keep their names, old IDs become Legacy IDs.
5. **Not sure what's next?**: `/whats-next` recommends one step; a short table of common answers; it forgets the conversation after `/clear`.
6. **Matt's other skills**: one line each with a link to Matt's docs, for skills not in the diagram.

Flowchart (Variant A of the prototype on branch `prototype/user-guide`): coarse stages, not the what's-next table node for node. `/setup-matt-pocock-skills` → `/conform` (existing repos only) → idea → `/grill-with-docs` → `/to-spec` → `/to-tickets` → `/implement` → `/code-review` → `/pr` or merge → `/retro` → `/clear` → back to idea. `/wayfinder` joins at `/to-spec`; `/triage` and `/diagnosing-bugs` join at `/implement` on an edge labelled "requirement written as approved". A highlighted subgraph "Requirements first" wraps `/to-spec` (proposed), `/to-tickets` (approved) and `/implement` (implemented). The drift hook is a dotted note off `/implement`. `/whats-next` is an unconnected side note: "ask at any point".

### Requirements changes

This repo has no `docs/requirements/` yet (it isn't conformed), so there are no Requirements to add, change or retire. See Further Notes.

## Testing Decisions

- A good test exercises external behaviour only: what a user or Claude sees (a hook's allow/deny decision and message, the files and commits a skill produces, the recommendation it prints), never the hook script's internal functions or a skill's prompt wording.
- **Drift check hook: automated tests at one seam.** Feed the hook the same JSON Claude Code sends on `PreToolUse` (a `tool_input.command` string) on stdin, with the working directory set to a throwaway git repo built per case, and assert on the decision (allow / deny) and the deny message. This is the highest seam: it covers command parsing, staging, exempt patterns, `.drift-ignore`, the trailer rules, `-F` / `-C` / `--amend`, the unseeable-commit denials and the "no README → pass" rule without reaching into the script. Cases include both `Bash` and `PowerShell` tool names, and a crash case confirming the hook configuration blocks on failure. The tests run under Git Bash with bash plus perl only, matching the hook's runtime.
- **`/conform` and `/whats-next`: scripted trial runs, not unit tests.** Skills are prompts, so they are checked the way ticket 09 checked `/to-spec` and `/to-tickets`: run the skill in a scratch repo set up to a known state, and compare what it produces against this Spec. For `/conform`: a small repo with a few modules, tests, a stale doc and a few legacy IDs, run through propose → install → one Area → re-run (resume) → re-run (upgrade). For `/whats-next`: one scratch-repo state (plus conversation setup) per table row, checking that the first matching rule wins and that a repo/conversation disagreement shows a warning.
- **Conventions**: a trial run of `/to-spec` → `/to-tickets` → `/implement` → `/code-review` in a conformed scratch repo, checking the requirements-first criterion, status moves, same-commit landing and the review flags. Ticket 09 is the prior art and passed for the first two skills.
- **README**: the mermaid diagram renders (GitHub preview), and the guide is checked against this Spec's six sections.
- Prior art: no automated tests exist in this repo yet. The trial in ticket 09 (`C:\Users\tavai\Documents\stoops-trial`) and the prototypes on `prototype/whats-next` and `prototype/user-guide` are the closest precedent.

## Out of Scope

- Multi-context repos (how Areas relate to `GLOSSARY-MAP.md` contexts, and per-context `docs/requirements/`). The first version targets single-context repos.
- Requirement layers (stakeholder needs separate from system requirements). A Spec's user stories act as the needs layer, and `Source:` traces requirements to them.
- Generating a traceability matrix. Requirement IDs in Specs, tickets and test names make it possible later.
- Rewriting existing tests to Requirement IDs during conform. Tests move to the new IDs as they're touched.
- Forking or editing mattpocock-skills, and wrapper skills around his skills.
- A git pre-commit hook for human commits.
- A Stop hook that runs `/whats-next` automatically.
- A coverage sweep on re-running `/conform` in a fully conformed repo.
- A linter for EARS patterns or requirement format.
- A separate marketplace repo, and pinning a mattpocock-skills version range.

## Further Notes

- Domain terms (Requirements, Area, Conform, Requirement ID, Legacy ID, Requirement status, Requirements-first step, Pass criterion, Drift, Spec) are defined in `GLOSSARY.md`. ADR 0001 records why verification is derived, not stored.
- Research behind the decisions sits on local branches: `research/matt-skills-conventions` (01), `research/plugin-hook-mechanics` (02), `research/requirements-engineering-practice` (08). There's no git remote yet.
- The requirements-engineering research (08) noted that EARS was designed mainly for high-level stakeholder requirements and that our status words and never-reuse rule are house conventions, not taken from a standard. Both were accepted knowingly.
- Open question for `/to-tickets` or the first ticket: whether this plugin repo should conform itself (dogfood its own Requirements and drift check) once the plugin works. Nothing here assumes it does.
- `/whats-next` row 1 and `/conform`'s prerequisite both detect Matt's setup by the same signals (his `CLAUDE.md` section and `docs/agents/issue-tracker.md`); they should share that definition.
