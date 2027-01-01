# 01: Stories are saved and traced through the installed conventions

Status: resolved
Blocked by: .scratch/conform-new-repos/issues/01-area-creation-rule.md (area-creation rule, which edits the same installed `CLAUDE.md` text and bumps the same format version)

## What to build

A conformed repo saves each Spec's user stories somewhere durable, and a requirement's `Source:` leads to them. The installed `CLAUDE.md` rule that covers `/to-spec` also tells the agent to copy the Spec's user stories, exactly as written, into a stories file for the feature, named by the same slug as the Spec's directory, in a tracked `docs/stories/` directory. The file opens with a `Spec:` line naming the Spec, is never edited afterwards, and has no IDs or status. `Source:` on a requirement written from that Spec names the stories file; work with no Spec still names the ticket, and `conform (derived from code)` is unchanged. The installed README format describes `Source:` this way. `/conform` creates no `docs/stories/` directory; it appears with the first stories file. Existing `Source:` entries are left as written.

The installed text changes, so the format version is bumped on top of the area-creation ticket's bump, and an already-conformed repo gets the rule on its next `/conform` re-run through the existing upgrade path.

## Acceptance criteria

- [x] The `CLAUDE.md` template's `/to-spec` rule says to copy the Spec's stories to the stories file, with the `Spec:` header, unedited afterwards. The section still has its five rules and stays within its line limit.
- [x] The README format template describes `Source:` as the stories file, falling back to the ticket, with `conform (…)` unchanged and old entries left as written.
- [x] `/conform` is checked to create no stories directory.
- [x] The format version is bumped everywhere it is recorded, and the re-run upgrade path picks up the new text for a repo installed at the old version.
- [x] `tests/templates.test.sh` checks the stories-copy rule, the `Source:` description and the bumped version, and passes.
- [x] `tests/drift-check.test.sh` is run once and still passes.
- [x] Trial notes added to this ticket: a re-run on a repo installed at the old format version (`conform-trial-setup.sh --installed`, then `conform-rerun-check.sh … upgrade`), saying so if followed by hand.

## Trial notes

- The section has six rules (the area-creation ticket added the sixth), not five; it is 14 lines, within the 15-line limit. The stories-copy text went into rule 2 and the source wording into rule 4, so no rule was added.
- Format version bumped v2 to v3 in the README template marker and the `SKILL.md` progress example; `tests/templates.test.sh` checks both agree and that the template is v3.
- "`/conform` creates no stories directory" is checked by `tests/templates.test.sh`: nothing under `skills/conform/` mentions `docs/stories`, so the skill has no step that could create it.
- Re-run trial: `conform-trial-setup.sh --installed` (format v1), then the upgrade followed **by hand** (a nested `claude -p` run is refused in auto mode): README format span and `CLAUDE.md` section replaced from the templates, `progress.md` set to v3, one commit. `conform-rerun-check.sh <repo> <before> upgrade` passed all checks. The repo's `CLAUDE.md` then carried the stories-copy rule and no `docs/stories/` existed.
- `tests/templates.test.sh` passes (67 checks). `tests/drift-check.test.sh` run once: 148 passed, 0 failed, 0 skipped.
