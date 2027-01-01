# Requirements

<!-- stoops-skills:format v15 -->
Each Area has one file in this directory describing what that part of the system does now. Requirements describe the code as it is; when behaviour changes, the requirement changes in the same commit.

## File format

An area file has a header (area name, code, one-paragraph scope), then `## Requirements`: a flat list in ID order. One requirement:

```markdown
### req-aut-003: Lock after repeated failures

When a user fails sign-in 5 times within 15 minutes, the system shall lock the account for 30 minutes.

- Status: implemented
- Rationale: Slows password guessing without permanent lockouts that need support.
- Verification: test: tests/auth.test.ts "req-aut-003 locks after 5 failures"
- Source: docs/stories/login-hardening.md
- Legacy ID: AUTH-12
```

- **Requirement ID**: `req-xxx-nnn`. `xxx` is the Area's three-letter code from the table below; `nnn` is zero-padded and unique within the Area. IDs are never reused and never encode type.
- **Attributes**, in this order: Status, Rationale, Verification, Source, Legacy ID (only when one exists; comma-separated if several), then any optional attributes listed under Conventions.
- **Status** is lifecycle only: `proposed`, `approved`, `implemented`, `retired`. Whether a requirement is verified is never stored; it's found by checking its pass criterion.
- **Rationale** is required in every status. `unknown (derived from code)` keeps a requirement *proposed* until someone writes the reason or confirms it's arbitrary ("historical; no known constraint"). When an ADR clearly states the reason, the value may end with a link to it, such as `See docs/adr/0003-slug.md`. The link is optional and the drift check ignores it.
- **Verification**: method (`test`, `inspection`, `analysis`, `demonstration`) plus pass criterion. `TBD` is allowed only before *implemented*. A `test:` pass criterion names one or more tests, `test: <path> "<name>"[; <path> "<name>"]…`; a path can't contain `;` and a test name can't contain `";`.
  The trace check (`lib/trace-check.sh`) fails when a `test:` pass criterion or a Requirement ID cited in a test or in source code (a Citation) doesn't resolve. On a commit, it also fails when a new test listed here has no live Requirement ID in its name (`req-xxx-nnn` or `req_xxx_nnn`).
- **Source** is required and append-only: the stories file (`docs/stories/<slug>.md`) of the Spec that wrote the requirement, or the ticket when there was no Spec, or `fix: <one-line description>` (with no `;` in it) for a bug fix with no ticket, or `conform (derived from code)`. A second source is appended to the same `Source:` line after `; `. A `Source:` drawn from any other doc is written `<path> @ <sha>`, `<sha>` being the commit the doc was read at, so `git show <sha>:./<path>`, run from the area file's Component folder (the repo root for a root area file), still finds it after the doc is deleted; if that folder has moved since `<sha>`, use its path at that commit. Entries written before the stories files existed stay as written; the one allowed edit to an existing entry is appending ` @ <sha>` to a bare doc path. The one other change is to how a path is written: when `/conform` moves an Area into a Component, it rewrites the path to be read from there.
- **Legacy ID** is history: it stays as written, even after the old scheme retires, splits or replaces that ID. While the old scheme is still maintained (until its docs are retired), record what replaced a retired ID in the old scheme itself, such as a `Replaced by:` clause on the retired entry, so tools and readers can follow it.
- **Paths** (a column of the Area table below): the source the Area owns, as comma-separated, gitignore-style patterns anchored at the repo root (in a Component's table, at the Component), such as `/src/auth/, /bin/export.sh`; no source path has two owners. The drift check asks each Area whose source a commit changes to answer for itself. An Area with no code yet has an empty cell, and a retired Area's paths are removed.
- **Components**: a subfolder with its own `.scratch/` or `docs/requirements/` is a Component, and the nearest one above a file owns it. A Component's `docs/requirements/README.md` holds only its Area table; this README alone holds the format and conventions. Everything written in a Component's table, area files and `.drift-ignore` is relative to the Component: `Paths` and ignore patterns are anchored at its folder and reach nothing outside it, `test:` paths and `Source:` paths are read from it, and one naming a file outside it, such as a stories file at the root, is written with `../`, never leading out of the repo. Area codes and Requirement IDs are unique across the repo. A changed source file that no Area claims is answered for only by an area file of its own Component (the nearest one with a requirements README, or the root), or by a trailer; a trailer that names an Area or a requirement counts only when that Area is in that folder. `.scratch/` at any depth and each such Component's `docs/` are not source.
- **Retired**: the heading becomes `### ~~req-aut-002~~: <title> (retired)` with a `Retired:` attribute giving the reason and the Spec or issue.
- One "shall" per requirement. Error or rejection behaviour is its own requirement.
<!-- /stoops-skills:format -->

## Areas

| Code | Area | File | Scope | Paths |
|---|---|---|---|---|
{{AREA_ROWS}}

Retired area codes stay in the table, marked retired.

## Conventions

Optional attributes: none yet. Add, for example, `Priority (must/should/could)` or `Type (FR/NFR)` here, then use them in every area file.
