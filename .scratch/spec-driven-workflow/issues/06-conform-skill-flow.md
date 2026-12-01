# 06: Conform skill flow

Type: grilling
Status: resolved
Blocked by: 03, 04

## Question

How does the conform skill take an existing repo onto the spec-driven workflow?

- How does it divide the repo into areas, and does the user approve the area list before any drafting?
- In what order does it draft and review areas, and how does it fit across several sessions on a large repo (does it leave a progress file)?
- How does it find existing IDs to keep as Legacy IDs (tests, docs, commit messages, tracker references)?
- What does it do when the code and the existing docs or tests disagree about behaviour?
- What happens when it's run again on a repo that's already partly or fully conformed?
- How does it install the conventions from "How a ticket carries the requirements-first step" (04): the `## Stoops skills: Requirements` section in `CLAUDE.md`, the format in `docs/requirements/README.md`, and the `## Requirements` section in `CODING_STANDARDS.md` (creating the file if it's missing, merging if one exists)? How does it update them when the plugin's versions change?
- From "Drift check rules" (05): the hook switches on once `docs/requirements/README.md` exists, so at what point in conform should that file be written (before drafting, or only once the first area is reviewed)? Should conform seed `docs/requirements/.drift-ignore` with repo-specific patterns it detects (generated code, vendored dirs, fixtures)? The `CODING_STANDARDS.md` text to install is in 05's answer.

## Answer

Settled by grilling (2026-12-01).

**Prerequisite.** `/setup-matt-pocock-skills` can only be started by the user (`disable-model-invocation: true`), so conform can't run it. Conform checks for Matt's setup output (his `CLAUDE.md` section and `docs/agents/issue-tracker.md`). If either is missing, it tells the user to run `/setup-matt-pocock-skills` and then conform again, and does nothing else. Conform never writes Matt's docs itself.

**Flow on a new repo.**

1. **Propose areas.** Conform builds a list from the module and directory layout, `GLOSSARY.md` terms, and how the tests are grouped. Each area gets a 3-letter code, a name, a one-line scope and the source paths it covers. Every non-exempt source path belongs to exactly one area or is explicitly ignored. The user edits and approves the list before any drafting.
2. **Propose `.drift-ignore` patterns.** Conform detects generated code, vendored directories, fixtures and tracked build output, and proposes a pattern for each with a comment. It writes them once the user approves.
3. **Ask about Legacy IDs.** Conform scans tests, docs and code comments for ID-shaped tokens (`[A-Z]{2,}-\d+`, `REQ-…`, `FR-…`, `US-…`) and shows the patterns it found with a few examples of each. The user confirms which ones are requirement IDs. Commit messages and tracker references are skipped, because they name issues, not requirements.
4. **Install the conventions.** This is one commit containing:
   - the `CLAUDE.md` section;
   - `docs/requirements/README.md`, with the format and the area table listing every approved area;
   - the `CODING_STANDARDS.md` section;
   - `.drift-ignore`, with the approved patterns plus a `# conform: pending areas` block holding the source paths of every area not yet reviewed.

   The drift hook switches on with this commit. It protects reviewed areas straight away and never blocks work in pending ones.
5. **Draft and review each area**, in an order conform suggests (core, well-tested areas first) and the user can change. A session handles one area or a few small ones.
   - Conform reads the code, tests and docs, writes the area file with every requirement *proposed*, and runs the whole-set checks from ticket 03 on it.
   - The code wins when drafting, because Requirements describe current behaviour. Where docs or tests disagree with the code, or a test fails or is skipped, conform marks the conflict in review. If the doc is stale, the conflict goes on a cleanup list. If the code is a bug, the requirement still follows the code and conform files a `needs-triage` bug issue, which fixes code and requirement together later. Conform never writes intended behaviour into a requirement.
   - When the user approves the area:
     - if a test covers the requirement, conform sets it *implemented*, with the existing test as the pass criterion;
     - if no test covers it, conform sets it *approved* with `test: TBD` (or `inspection: <criterion>` where that's honest) and adds it to the verification-gap list;
     - if the rationale is unknown, the requirement stays *proposed* (`Rationale: unknown (derived from code)`), as decided in ticket 03.
   - Legacy IDs: a requirement may carry several, comma-separated, and one Legacy ID may split across several requirements.
   - Conform commits the area file and removes the area's paths from the pending block in `.drift-ignore`, both in the same commit. Each reviewed area is its own commit.
   - Verification gaps become `needs-triage` tracker issues, one per area.

**Progress file.** `.scratch/conform/progress.md` holds:
- the approved area list with each area's paths and state (pending / drafted / reviewed);
- the agreed order;
- the confirmed Legacy ID patterns;
- the open items: verification gaps, code-vs-docs conflicts and the cleanup list.

The path-to-area mapping lives only here, not in the README registry. The file stays after conform finishes, as a record of what was handed off, and the user may delete it.

**Existing test names.** The rule that a test's case name contains the Requirement ID applies to tests written or touched after conform. For requirements conform writes, the pass criterion names the existing test as it is, because renaming tests stays out of scope. This amends check 4 in the `CODING_STANDARDS.md` text from "Drift check rules" (05). The third bullet becomes:

```markdown
   - Flag an *implemented* requirement with verification method "test" when no
     test name contains its Requirement ID, unless its Source is
     `conform (…)` and the named test hasn't been touched in the range.
     Inspection, analysis and demonstration need no test.
```

**Conventions: ownership and upgrades.**
- `CLAUDE.md` `## Stoops skills: Requirements`: owned by stoops and placed between `<!-- stoops-skills:requirements -->` markers. Conform replaces it as a whole on every run.
- `docs/requirements/README.md`: the format part sits between `<!-- stoops-skills:format vN -->` markers and is replaced on upgrade. The area table and `## Conventions` belong to the repo and are never touched.
- `CODING_STANDARDS.md` `## Requirements`: owned by the user. Conform creates the file if it's missing and appends the section if it's absent. If the section exists and the plugin's version has changed, conform shows a diff and asks; it never overwrites.

**Re-runs.**
- *Partly conformed* (a progress file with pending areas): conform refreshes the conventions, reports where things stand (areas reviewed, gap count), and carries on with the next pending area. Pending areas can still be split, merged or added. Reviewed areas don't change.
- *Fully conformed* (README exists, and either every area is reviewed or there's no progress file): conform only upgrades the conventions. There's no coverage sweep, because new behaviour reaches Requirements through Specs and tickets, and the path mapping can't be rebuilt reliably once the progress file is gone.

**Glossary.** Added **Area** and **Conform**. No ADR: every choice here is cheap to change and explained by the flow itself.
