# 01: Area-creation rule in the installed conventions

Status: resolved
Blocked by: None (can start immediately)

## What to build

The installed `CLAUDE.md` section tells `/to-spec`, and `/implement` for work with no Spec, what to do when a new requirement fits no existing Area. They propose an Area (three-letter code, name, one-line scope) in the same message as the requirements, and create it only after the user approves. Creating it means adding a row to the Area table in `docs/requirements/README.md` and creating the area file, in the same commit as the first requirement written into it. The rule applies to every conformed repo, new or existing. The installed text changes, so the format version is bumped, and an already-conformed repo gets the rule on its next `/conform` re-run through the existing upgrade path.

## Acceptance criteria

- [x] The `CLAUDE.md` template carries the Area-creation rule: propose with the requirements, never create silently, row and file land in the same commit as the first requirement.
- [x] The rule covers `/to-spec` and `/implement` for work with no Spec.
- [x] The format version is bumped everywhere it is recorded, and the re-run upgrade path picks up the new text for a repo installed at the old version.
- [x] `tests/templates.test.sh` checks the new rule and the bumped version, and passes.
- [x] `tests/drift-check.test.sh` is run once and still passes.
- [x] Trial notes added to this ticket: a re-run on a repo installed at the old format version (`conform-trial-setup.sh --installed`, then `conform-rerun-check.sh … upgrade`), saying so if followed by hand.

## Trial notes

Re-run on a repo installed at the old format version, followed by hand (a nested `claude -p` run is refused in auto mode). `conform-trial-setup.sh --installed` now builds the v1 text: the current templates minus rule 6, with the README marker set to v1. I followed the upgrade steps of `skills/conform/rerun.md` in that repo: replaced the README format span and the `CLAUDE.md` section, left `CODING_STANDARDS.md` alone (its text is unchanged) and made one commit. `conform-rerun-check.sh <repo> <before> upgrade` passed: format marker changed (v1 to v2), area table and Conventions untouched, format span still closed. The repo's `CLAUDE.md` gained rule 6.

`tests/drift-check.test.sh` was run once on the implementation commit: 148 passed, 0 failed. `tests/templates.test.sh` passes.

Review (`/code-review 0108341`): no standards violations. The spec review found that the upgrade steps never updated the `Format version:` line in `progress.md`; step 4 was added to `skills/conform/rerun.md` for that.
