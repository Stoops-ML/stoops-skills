Status: ready-for-agent

# Conform retires legacy requirements docs

## Problem Statement

A repo being conformed usually has legacy requirements docs: the documents (often under a `docs/specs/` directory, carrying IDs such as `SPEC-FLIGHT-009`) that described what the system should do before Requirements existed. Once every Area is reviewed, the Requirements replace them, and the user's practice is to delete them from the repo. `/conform` has no step for this. It lists stale docs under `## Open items` and stops there; a fully conformed re-run does nothing. Deleting by hand has hidden costs:

- Requirements drafted from a doc name it as a bare `Source:` path, and `Source:` is append-only, so after the delete every such link points at a file that no longer exists. Nothing (drift check, `/code-review`) notices.
- Content in the doc that no requirement covers (design reasons, behaviour nobody coded yet) is lost silently.
- ADRs, the README and code comments may link to the deleted files.
- `progress.md` and its open items linger with no defined end.

## Solution

`/conform` gains a retire step for legacy requirements docs, at format v5:

- At install, conform proposes the repo's legacy requirements docs alongside the Legacy ID scan; the user confirms the list and it is recorded in `progress.md`.
- When drafting, a `Source:` drawn from a doc is pinned to the commit it was read at (`<path> @ <sha>`), so `git show <sha>:<path>` keeps working after the delete.
- When the last Area is reviewed (or on a later re-run), conform offers the retire step. It lists each doc's sections that no requirement covers and asks, per section, for an ADR, a `proposed` requirement, or discard. It commits those, files a ticket for the follow-ups, then, after an explicit yes to the final file list, deletes the docs, fixes links to them and removes `progress.md` in one commit.
- The user may decline; conform remembers that and stops offering.
- Repos conformed at v4 get their doc-based `Source:` entries pinned on upgrade.
- `/whats-next` recommends `/conform` while the retire step is unfinished.

## User Stories

1. As a user conforming a repo, I want conform to propose which documents are legacy requirements docs during the install, so that the list is settled before any Area is drafted.
2. As a user, I want the proposal built from the paths that hold my confirmed Legacy ID tokens and from doc directories such as `docs/specs/`, so that I don't have to hunt for them myself.
3. As a user, I want to edit the proposed list before it is recorded, so that a doc I want to keep is never on it.
4. As a user, I want the confirmed list recorded in `progress.md` under `## Legacy requirements docs` with a state, so that a later session knows what to retire.
5. As a user, I want feature Specs (the one-off kind under `.scratch/`) never treated as legacy requirements docs, so that conform doesn't touch the workflow's own files.
6. As a user conforming a repo with no source, I want the legacy requirements docs step skipped, so that I'm not asked questions with no answers.
7. As a user reviewing a drafted Area, I want each requirement drawn from a doc to carry `Source: <path> @ <sha>`, so that its origin stays readable after the doc is deleted.
8. As a user, I want `<sha>` to be the commit the doc was read at, so that the pinned text is what the requirement was actually drawn from.
9. As a user with a repo conformed at v4, I want the upgrade to v5 to append ` @ <sha>` to each bare `Source:` path that names a legacy requirements doc, so that my existing requirements survive the delete too.
10. As a user, I want that `<sha>` to be the commit that added the `Source:` line, so that it points at the doc as it was when the requirement was drafted.
11. As a reader of the Requirements README, I want the `Source` rule to state that appending a commit pin is the one allowed change to an existing entry, so that the append-only rule stays clear.
12. As a user who just approved the last pending Area, I want conform to offer the retire step straight away, so that I don't have to remember to re-run.
13. As a user who stops after the last Area, I want a later `/conform` re-run to offer the retire step, so that nothing is lost by stopping.
14. As a user who wants to keep the docs, I want to decline the retire step and have that remembered as `kept`, so that re-runs stop asking.
15. As a user who declined earlier, I want to be able to ask conform to retire the docs later, so that `kept` isn't permanent.
16. As a user whose repo was conformed before v5 and has no recorded list, I want the retire step to propose one using the same rules as the install, so that older repos can retire their docs too.
17. As a user, I want conform to list each section of each doc that no requirement covers, so that I see what would be lost.
18. As a user, I want to answer each uncovered section with ADR, requirement or discard, so that I decide what is kept.
19. As a user, I want nothing deleted until every uncovered section has an answer, so that content is never dropped by accident.
20. As a user, I want my answers recorded in `progress.md` as I give them, under `State: drafted`, so that a lost session resumes where I stopped.
21. As a user answering "ADR", I want the ADR written with the next free number in the format the ADR pass enforces, so that it fits the existing ADRs.
22. As a user with no `docs/adr/` directory, I want conform to create it starting at `0001` on the first ADR, so that the answer is never blocked.
23. As a user answering "requirement", I want it written as `proposed` in the matching reviewed area file, with `Source: <doc path> @ <sha>`, so that it enters the normal lifecycle.
24. As a user, I want the new ADRs and requirements in one commit before the delete, so that the delete commit holds only deletions and link fixes.
25. As a user, I want a `needs-triage` ticket listing the new `proposed` requirements, so that someone picks up their implementation.
26. As a user, I want content that matches no Area listed in the same ticket, flagged as needing an Area, so that it isn't forced into the wrong one.
27. As a user, I want the remaining `## Open items` from `progress.md` (including stale docs that are not legacy requirements docs) moved into that ticket, so that they survive `progress.md` being removed.
28. As a user, I want conform to show the final list of files to delete and wait for an explicit yes, with no way to skip that, so that nothing is deleted without my approval.
29. As a user, I want conform to find links to the docs being deleted (in ADRs, READMEs, instructions files, code comments) and propose a fix for each, so that no link breaks.
30. As a user, I want each fix to point either at `<path> @ <sha>` or at the requirement that replaced the content, whichever fits, so that the reader lands somewhere useful.
31. As a user, I want mentions of Legacy IDs such as `SPEC-FLIGHT-009` left as they are, so that they keep tracing through the requirements that carry them.
32. As a user, I want the deletions, link fixes and removal of `progress.md` in one commit, so that the history shows exactly when the docs were retired.
33. As a user whose legacy doc is a file the drift check doesn't exempt (such as a `.docx` or a `.pdf` outside `docs/`), I want the delete commit to carry `Requirements: unchanged — legacy requirements docs retired`, so that the drift check lets it through.
34. As a user whose deleted docs are all exempt, I want no trailer, so that the commit message stays clean.
35. As a user, I want conform finished once `progress.md` is gone, so that a re-run reads the repo as fully conformed.
36. As a user, I want stale docs that aren't legacy requirements docs (user guides, how-tos) never deleted by conform, so that the feature stays narrow.
37. As a user asking `/whats-next`, I want it to recommend `/conform` when every Area is reviewed and the retire step is `pending` or `drafted`, so that the last step isn't forgotten.
38. As a user who chose `kept`, I want `/whats-next` not to recommend the retire step, so that my decision is respected.

## Implementation Decisions

- **Why delete.** See ADR 0002: Requirements become the only description of the system, and the trace survives through pinned `Source:` entries and Legacy IDs.
- **New term.** **Legacy requirements doc** is in `GLOSSARY.md`: a document that described what the system should do before the repo was conformed, replaced by Requirements once its Areas are reviewed and then deleted. It is distinct from **Spec**; feature Specs are never candidates.
- **Format v5.** The format version moves from v4 to v5 because of the pinned `Source:` form and the new `progress.md` section. The Requirements README template's `Source` rule gains: a `Source:` drawn from a doc is written `<path> @ <sha>`, and appending ` @ <sha>` to an existing bare doc path is the one allowed edit to an existing entry.
- **Install (conform step 4).** After the Legacy ID patterns are confirmed, conform proposes legacy requirements docs: files holding confirmed Legacy ID tokens, plus files in doc directories that read as requirements documents (such as `docs/specs/`). Never `.scratch/`, `docs/requirements/`, `docs/stories/`, `docs/adr/` or `docs/agents/`. The user edits and confirms. Skipped for repos with no source.
- **`progress.md` section.** A new `## Legacy requirements docs` section holds `State:` and the confirmed paths. States: `pending` → `drafted` → `retired`, or `kept` on a decline. Under `drafted` it also records each uncovered section and its answer (ADR / requirement / discard). It is written only when the list is non-empty.
- **Draft-area.** The `Source` rule changes from a bare doc path to `<path> @ <sha>`, with `<sha>` the commit at `HEAD` when the doc was read.
- **Upgrade v4→v5 (rerun "Upgrade").** For each bare `Source:` path in an area file that names a legacy requirements doc (or, with no recorded list, any doc path), append ` @ <sha>`, where `<sha>` is the commit that added that `Source:` line. This goes in the upgrade commit.
- **Retire step.** This is a new sibling file of the conform skill, next to the ADR pass, reached from `SKILL.md` as its own step.
  - **When it runs:**
    - offered right after the last Area's commit in draft-area;
    - offered on a fully conformed or partly conformed re-run when every Area is reviewed and the state is `pending` or `drafted`;
    - run on request when the state is `kept`.
  - **Missing list:** when the list is missing, it is proposed then, using the install rules plus doc paths named in `Source:`.
  - **Coverage pass:** per doc, list the sections no requirement covers and collect answers, recording them as given.
  - **Commit 1 (only when there is at least one ADR or requirement):**
    - new ADRs, with the next free number (creating `docs/adr/` when missing);
    - new `proposed` requirements in the matching reviewed area files, with the next free Requirement ID in that Area and a pinned `Source:`.
    - All files are exempt from the drift check, so no trailer is needed.
  - **Ticket:** one `needs-triage` ticket in the repo's tracker listing:
    - the new requirements;
    - content with no Area;
    - the remaining `## Open items`.
    - It is skipped when all three are empty.
  - **Link scan:** search tracked files for paths of the docs being deleted, and propose a fix per link. Legacy ID tokens are not links and are left alone.
  - **Commit 2, after an explicit yes to the shown file list:**
    - delete the docs;
    - apply the link fixes;
    - remove `progress.md` (when tracked; otherwise delete it and say so).
    - Add the `Requirements: unchanged — legacy requirements docs retired` trailer only when a staged file isn't exempt. Message: `Retire legacy requirements docs`, body listing the files.
  - **Approval:** there is no flag or path that deletes without that explicit yes.
- **Decline.** Set `State: kept` in `progress.md` and keep the file. A re-run whose only unfinished item is `kept` counts as fully conformed and doesn't offer the step.
- **Re-run case test.** "Partly conformed" keeps its two existing tests. The retire offer is a separate check made in both cases, from the `progress.md` section.
- **`/whats-next`.** `facts.sh` gains a fact, say `conform_retire=pending|drafted|kept|none`, read from the `progress.md` section, and only meaningful when `conform_partial=no`. The decision table gains a rule after "the repo isn't conformed": every Area reviewed and `conform_retire` is `pending` or `drafted` → `/conform`, started by the user.
- **Docs.** The README's "Conforming an existing repo" gains a step for retiring legacy requirements docs, and the "Along the way" list notes that doc `Source:` entries are pinned. The README's existing line that `Source:` never points at a file that isn't kept is updated to cover pinned doc paths.

## Testing Decisions

- Test external behaviour only: the files and commits a run leaves, and the facts a script prints. Never test the skill's wording.
- **`whats-next-facts.test.sh`** (existing seam, script at its command line): cases for the new fact, covering no section, `pending`, `drafted`, `kept` and `retired` (section absent because `progress.md` is gone), and for a CRLF `progress.md`. Prior art: the existing `conform_partial` cases.
- **`templates.test.sh`** (existing seam): the README template carries the v5 marker and the pinned `Source` rule. The conform skill links to the new retire-step file, and that file exists.
- **Conform trials** (existing scripts, extended):
  - `conform-trial-setup.sh` gains `--legacy`, which adds a `docs/specs/` legacy requirements doc with Legacy ID tokens, a section no code covers, and a link to it from an ADR and from a doc. With `--installed` it builds a v4 repo whose area file has a bare `Source:` to that doc.
  - `conform-trial-check.sh --legacy` checks the install recorded the list in `progress.md`.
  - `conform-rerun-check.sh` gains:
    - `retire`: docs deleted; link fixes applied; `progress.md` gone; the ADR/requirement commit precedes the delete commit; the trailer is present only when a non-exempt file was staged.
    - `kept`: no commit, and `State: kept` set.
    - `upgrade` with `--legacy`: bare doc `Source:` entries now end in ` @ <sha>`, and `git show <sha>:<path>` succeeds.
- **Manual:**
  - the coverage pass's section list and answers;
  - the wording of offers and reports;
  - that the delete waits for an explicit yes.
  - The skill is a prompt, followed by hand in the scratch repo when the installed plugin is older (see `docs/agents/workflow.md`).
- **Drift check:** no hook change is planned. Confirm with `hook-try.sh` that the delete commit is denied without the trailer when it stages a non-exempt file, and allowed with it.

## Out of Scope

- Deleting or rewriting stale docs that are not legacy requirements docs (user guides, how-tos). They only move into the ticket.
- Deleting feature Specs, stories files or tickets.
- Rewriting Legacy ID mentions in ADRs, tests or code.
- Archiving docs to another path instead of deleting them.
- Changing the drift check hook or `/code-review` to verify that `Source:` paths exist.
- Retiring docs one Area at a time; retirement happens once, after every Area is reviewed.

## Further Notes

- The motivating case is a project conformed with plugin v0.2.2 whose `docs/specs/` holds `SPEC-FLIGHT-*` docs referenced from ADRs 0008, 0011, 0012 and 0015. Its `progress.md` already says to "retire that spec file when the Area is reviewed", an ad-hoc instruction this feature replaces.
- Why conform deletes legacy requirements docs, rather than keeping or archiving them, is recorded in ADR 0002 (conform deletes legacy requirements docs).
