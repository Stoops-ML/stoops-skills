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

- [x] The `conform` skill lists uncovered sections per doc, takes an answer for each, records answers in `progress.md` as given with `State: drafted`, and deletes nothing while a section has no answer.
- [x] A resumed session with `State: drafted` shows the same list and answers. Manual.
- [x] The ADR and requirement commit comes before the delete commit, and the delete commit holds only deletions, link fixes and `progress.md`. The `retire` case of `conform-rerun-check.sh` checks:
  - the order of the two commits;
  - that the fixture's uncovered section produced either an ADR or a `proposed` requirement with a pinned `Source:`.
- [x] With no `docs/adr/` and an ADR answer, the directory is created and the ADR is `0001-…`. Checked by the `retire` case on a fixture built without `--adrs`.
- [x] The ticket lists new requirements and content with no Area. Manual (the new-requirement list also checked by the `retire` case; the no-Area branch is prose only, see trial notes).
- [x] Trial: in a `--legacy` scratch repo with every Area reviewed, run the retire step and answer the fixture's uncovered section. The `retire` case of `conform-rerun-check.sh` passes.

## Trial notes

Followed by hand from the repo root: the `conform` skill changed on this branch, so the installed plugin is older, and a nested `claude -p` run is refused in auto mode. Two trial repos, one per answer:

- `../stoops-trial-legacy-04a`, `conform-trial-setup.sh … --reviewed --legacy` (no `docs/adr/`), `HEAD` `74ecd9d`. Re-run: fully conformed at v5, ADR pass skipped (no directory), step 9 accepted. Coverage pass: AUTH-12 and AUTH-13 covered (by their Legacy IDs on req-aut-001/002), AUTH-14 uncovered, recorded `unanswered` under `State: drafted`, answered **ADR**. `docs/adr/` created with `0001-password-reset.md`, its `→` target recorded, then `Keep uncovered sections of legacy requirements docs`, follow-ups ticket, delete commit. `conform-rerun-check.sh … 74ecd9d retire`: all ok.
- `../stoops-trial-legacy-04b`, `… --reviewed --adrs --legacy`, `HEAD` `8ee8417`. Re-run: the ADR pass committed first (0004 rename, `# Logging`, duplicate 0003 to open items). Coverage pass: AUTH-14 recorded `unanswered`; the "resumed session" read that list back from `progress.md` (simulated: no new session, the list taken from the file rather than recomputed), then answered **requirement (aut)**. `req-aut-003` appended, `proposed`, `Source: docs/specs/authentication.md @ 32e621c…`, `Legacy ID: AUTH-14`; the ticket lists it under "New requirements". `conform-rerun-check.sh … 8ee8417 retire`: all ok, including "ticket lists the new requirement".
- Red first: the extended `retire` case on ticket 03's `../stoops-trial-legacy-03` failed only on "AUTH-14 became neither an ADR nor a requirement".
- Fixture change: `--legacy` without `--adrs` no longer creates `docs/adr/0001-lock-accounts.md`, so a fixture with no `docs/adr/` exists for the `0001` criterion. The `retire` case checks the ADR link only when an ADR carried AUTH-12 at the base.
- Found by the trial: the link scan's `git grep` hit the new ADR's `Drawn from <path> @ <sha>` line; `retire.md` now leaves out every mention already pinned, not only `Source:` lines. The check found the README's format example (`req-aut-003`) before the area file, and counted the ADR pass's rename as an added ADR; both fixed (diff-limited lookup, `-M`, numbering read from the parent of the keep commit).
- Not tried: a `requirement (no Area)` answer (listed under "Needs an Area" in the ticket) and a binary doc's sections. Prose only.
- Full suite (`tests/all.sh`): every suite passes; `drift-check.test.sh` 168 passed, 0 failed.
