# 04: Sections no requirement covers are kept before the delete

Status: ready-for-agent
Blocked by: 03

## What to build

Before the retire step's delete, the `conform` skill runs a coverage pass. For each legacy requirements doc, it lists the sections no requirement covers and asks, per section: make it an ADR, make it a `proposed` requirement, or discard it. It records each answer in `progress.md` under `## Legacy requirements docs` as it's given, and sets `State: drafted`, so a lost session resumes with the same list and answers. Nothing is deleted until every section has an answer.

When at least one answer is ADR or requirement, one commit comes before the delete commit:

- **ADRs:** each gets the next free number, in the format the ADR pass enforces. `docs/adr/` is created, starting at `0001`, when it's missing.
- **Requirements:** each is written `proposed` in the matching reviewed area file, with the next free Requirement ID in that Area and `Source: <doc path> @ <sha>`.

The retire step's `needs-triage` ticket also lists the new requirements, plus any content that matches no Area (flagged as needing an Area).

## Acceptance criteria

- [ ] The `conform` skill lists uncovered sections per doc, takes an answer for each, records answers in `progress.md` as given with `State: drafted`, and deletes nothing while a section has no answer.
- [ ] A resumed session with `State: drafted` shows the same list and answers. Manual.
- [ ] The ADR and requirement commit comes before the delete commit, and the delete commit holds only deletions, link fixes and `progress.md`. The `retire` case of `conform-rerun-check.sh` checks:
  - the order of the two commits;
  - that the fixture's uncovered section produced either an ADR or a `proposed` requirement with a pinned `Source:`.
- [ ] With no `docs/adr/` and an ADR answer, the directory is created and the ADR is `0001-…`. Checked by the `retire` case on a fixture built without `--adrs`.
- [ ] The ticket lists new requirements and content with no Area. Manual.
- [ ] Trial: in a `--legacy` scratch repo with every Area reviewed, run the retire step and answer the fixture's uncovered section. The `retire` case of `conform-rerun-check.sh` passes.
