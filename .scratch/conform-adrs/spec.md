Status: ready-for-agent

# Conform ADRs

## Problem Statement

`/conform` brings a repo's Requirements, conventions and code onto the spec-driven workflow, but it ignores the repo's existing ADRs. Its prerequisite step says "never write Matt's docs", and `docs/adr/` is one of those docs, so existing ADRs are never normalised. Draft-area reads only an Area's code, tests and "the docs that mention it", so the reasons recorded in ADRs never reach the Requirements they explain. A conformed repo can end up with ADRs that break Matt's format (no number, no title) and Requirements that give no pointer to the decision behind them.

## Solution

Conform gains an ADR pass, scoped to `docs/adr/` only, covering two things:

- **Format.** Fix the filename (`NNNN-slug.md`) and the `# Title` heading of existing ADRs, after the user approves the list of renames. Never edit the decision, the reasoning or the options.
- **Link to Requirements.** The requirement format gains an optional `Rationale` attribute, a link to an ADR. Draft-area fills it only when an ADR clearly states why the requirement exists.

Whether an ADR is still true is a human call and is out of scope.

## User Stories

1. As a user conforming a repo, I want `/conform` to find ADRs in `docs/adr/` that lack a number, slug or title, so that they match Matt's ADR format.
2. As a user, I want to approve the list of proposed renames before any file changes, so that nothing is renamed that I did not see.
3. As a user, I want conform to change only filenames and add missing titles, so that the recorded decisions are never rewritten.
4. As a user, I want a missing title derived from the filename, so that no content is invented.
5. As a user, I want no Status line added, so that conform does not guess a value Matt's format makes optional.
6. As a user, I want a file with no number to get the next free number, ordered by commit date from `git log`, so that the sequence stays chronological.
7. As a user, I want links to a renamed file updated in tracked files, so that no link breaks.
8. As a user, I want existing numbers never changed and gaps left alone, so that links to numbered ADRs stay valid.
9. As a user, I want a duplicate number listed under "Open items" in `progress.md`, so that I decide which ADR keeps it.
10. As a user, I want the ADR pass as its own commit after the install commit, so that the history separates the conventions from ADR fixes.
11. As a user, I want that commit to need no `Requirements:` trailer, so that the exempt `docs/**` path works as it does today.
12. As a user, I want `progress.md` to track the ADR pass with the existing states (`pending`, `drafted`, `reviewed`), so that a lost session can resume.
13. As a user, I want the proposed renames recorded in `progress.md`, so that a resumed session shows the same list.
14. As a user writing a Requirement, I want an optional `Rationale` attribute holding a link such as `docs/adr/0003-slug.md`, so that a reader can find the decision behind it.
15. As a user, I want draft-area to fill `Rationale` only when an ADR clearly states the reason for that requirement, so that links are never invented.
16. As a user, I want `Rationale` never to be required and the drift check to ignore it, so that it adds no new blocking.
17. As a user, I want draft-area to read `docs/adr/` once per Area it drafts, so that relevant ADRs are considered.
18. As a user, I want only `pending` or `drafted` Areas to get `Rationale` links, so that reviewed Areas are left alone unless I ask.
19. As a user of a repo with no source, I want the ADR pass to run there too, so that decisions recorded before code are conformed.
20. As a user with a repo already conformed at format v3, I want the next `/conform` re-run to bring in the `Rationale` format and the ADR pass, so that I need no manual migration.
21. As a user with no `docs/adr/` directory, I want conform to skip the pass quietly, so that it never creates the directory.
22. As a maintainer, I want the ADR pass covered by a repeatable trial, so that a later change cannot silently break it.

## Implementation Decisions

- **Scope.** Only `docs/adr/`. Other directories (such as `docs/decisions/`) are not searched and nothing moves between directories.
- **Format authority.** Matt's ADR format (`NNNN-slug.md`, a `# Title`, optional Status, Considered Options and Consequences) is the reference. Conform fixes only the required parts: the filename and the title.
- **Renames.** A file counts as numberless when its name has no four-digit prefix. Slugs are kebab-case of the title or the old name. Numbering starts from the highest existing number, assigning new numbers in commit-date order. Existing numbers are never changed. A duplicate number is reported, not fixed. Links to old names in tracked files are updated in the same commit.
- **Approval.** The full rename list is shown and approved before any change, as with Areas.
- **Flow.** The ADR pass is separate from the install commit and from Area drafting. It runs as its own commit after install. In `progress.md` it is an `## ADRs` entry with the existing states, plus the proposed renames and any duplicate-number items under "Open items". It also applies to repos with no source.
- **No directory, no pass.** If `docs/adr/` does not exist, the pass is skipped and the directory is not created.
- **Rationale attribute.** `templates/requirements-readme.md` documents an optional `Rationale` attribute whose value is a link to an ADR. Draft-area reads `docs/adr/` once per Area and fills the attribute only where an ADR clearly states the reason. The drift check does not read it.
- **Reviewed Areas.** Areas already `reviewed` are not revisited unless the user asks.
- **Format version.** The installed README text changes, so its format marker goes from v3 to v4. The existing re-run upgrade path (`rerun.md`) delivers the new text and the ADR pass to repos conformed at v3. The `progress.md` form's `Format version` follows.
- **Files affected.** `skills/conform/SKILL.md`, `skills/conform/draft-area.md`, `skills/conform/rerun.md`, `skills/conform/no-source.md`, `templates/requirements-readme.md`, the `progress.md` form in `SKILL.md`, and the tests under `tests/`.
- **No ADR and no glossary term.** The decision is easy to reverse, and `Rationale` is an attribute name, not a domain term.

## Testing Decisions

- A good test checks externally visible results (file names, headings, links, `progress.md` content), not the wording of the skill's prose.
- **`tests/templates.test.sh`** (existing, fast): the requirements README template documents `Rationale` and carries format marker v4; `SKILL.md`, `draft-area.md`, `rerun.md` and `no-source.md` mention the ADR pass; links between them resolve.
- **The `/conform` trial** (existing, run by hand per `docs/agents/workflow.md`): add an ADR case. The scratch repo gets a `docs/adr/` with one numbered ADR, one numberless ADR, one ADR with no title, and one pair with a duplicate number. The check confirms: a separate ADR commit; only the numberless file renamed, with the next free number; a title added to the untitled file; decision text byte-identical; the duplicate left alone and listed in `progress.md`; a link to the old name updated; no ADR directory created in a repo without one.
- **Re-run trial:** a repo at format v3 with ADRs gets the v4 README and the ADR pass on re-run, and a second re-run changes nothing.
- `tests/drift-check.test.sh` (slow): no new cases. Run it once to confirm nothing regressed.
