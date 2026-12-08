# 01: Install records legacy requirements docs, and drafting pins `Source:` (format v5)

Status: ready-for-agent
Blocked by: None (can start immediately)

## What to build

The format version moves to v5. The Requirements README template's `Source` rule says a `Source:` drawn from a doc is written `<path> @ <sha>` (the commit the doc was read at), and that appending ` @ <sha>` to an existing bare doc path is the one allowed edit to that append-only attribute (ADR 0002).

During the install, right after the Legacy ID patterns are confirmed, the `conform` skill proposes the repo's legacy requirements docs. It looks at files holding confirmed Legacy ID tokens, plus files in doc directories that read as requirements documents (such as `docs/specs/`). It never proposes anything under `.scratch/`, `docs/requirements/`, `docs/stories/`, `docs/adr/` or `docs/agents/`. The user edits the list and confirms it. A non-empty list is written to a new `## Legacy requirements docs` section of `progress.md` with `State: pending`; an empty list writes no section. A repo with no source skips the step.

When drafting an Area, a `Source:` drawn from a doc is written `<path> @ <sha>`, with `<sha>` the commit at `HEAD` when the doc was read.

The trial fixture gains a legacy requirements doc so later tickets can use it.

## Acceptance criteria

- [ ] The requirements README template carries the v5 format marker and the pinned `Source` rule, including the one allowed append. `tests/templates.test.sh` checks both and passes.
- [ ] The `conform` skill proposes legacy requirements docs after the Legacy ID patterns, never from the excluded directories, and records a confirmed non-empty list in `progress.md` as `## Legacy requirements docs` with `State: pending`. The `progress.md` template in the skill shows the section.
- [ ] The no-source path skips the step and writes no section. Manual (read the no-source branch).
- [ ] The `conform` skill's draft step writes doc-based `Source:` entries as `<path> @ <sha>`.
- [ ] `conform-trial-setup.sh --legacy` adds a `docs/specs/` legacy requirements doc. The doc carries Legacy ID tokens and one section no code covers, and an ADR and another doc link to it. It combines with `--installed` and `--adrs`.
- [ ] `conform-trial-check.sh <repo> --legacy` checks that `progress.md` lists the fixture doc under `## Legacy requirements docs` with `State: pending`.
- [ ] Trial: install in a `--legacy` scratch repo and draft one Area. `conform-trial-check.sh --legacy` passes, and the drafted area file has a pinned `Source:` for the fixture doc (manual).
