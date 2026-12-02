Status: ready-for-agent

# Saved user stories

## Problem Statement

`/to-spec` writes user stories into a Spec, and each requirement's `Source:` points back at that Spec. But a Spec is one-off and unmaintained, and it lives under `.scratch/`, which some repos don't keep. In those repos the `Source:` path is dead and the stories, the only record of who wanted a behaviour and why, are gone. Even where the Spec survives, a reader of an area file has no way to reach the stories behind a requirement except by knowing to follow `Source:` to a Spec. A requirement's Rationale says why the behaviour exists, but nothing durable says who it is for. Stories are not requirements and must not become a second source of truth, so the answer is not a second living store.

## Solution

Stories get a durable, frozen home. When a Spec is written, its user stories are also saved as one file per feature in a tracked directory, written once and never maintained. A requirement's `Source:` names that file, so the trace survives whether or not the repo keeps `.scratch/`. The stories file carries a header line back to its Spec. Stories stay distinct from requirements: they have no IDs, no status and no upkeep. `/code-review` flags a `Source:` path that doesn't exist. The glossary gains a **User story** term that says all of this.

## User Stories

1. As a developer reading an area file, I want each requirement's `Source:` to lead to the user stories behind it, so that I can see who wanted the behaviour and why.
2. As a developer in a repo that discards `.scratch/`, I want the stories to survive outside it, so that `Source:` links never point at a file that isn't kept.
3. As a developer in a repo that keeps `.scratch/`, I want the stories file to link back to its Spec, so that I can reach the implementation decisions and Requirements changes too.
4. As a maintainer, I want stories files to be frozen, so that they never become a second source of truth that drifts from the Requirements.
5. As a maintainer, I want stories to have no IDs and no status, so that there is nothing to keep current after the Spec ships.
6. As a developer, I want stories kept separate from requirements, so that I never mistake a want for what the system shall do.
7. As a developer, I want the stories file named after the feature slug, so that I can match it to its `.scratch/<feature>/` Spec at a glance.
8. As a user running `/to-spec`, I want the agent to copy the stories into the stories file without my asking, so that the convention is followed by default.
9. As a user, I want Matt's `/to-spec` left unmodified, so that the plugin keeps layering on his skills rather than forking them.
10. As a user, I want the stories-copy instruction in the installed `CLAUDE.md` rules, so that `/conform` ships it to every repo.
11. As a developer, I want the stories-copy instruction to fit inside the existing rule about `/to-spec`, so that the installed section stays short.
12. As a developer fixing a bug with no Spec, I want `Source:` to name the ticket as it does today, so that I'm not forced to invent stories.
13. As a developer, I want `conform (derived from code)` unchanged, so that conformed requirements are not given invented stories.
14. As a maintainer, I want `Source:` to remain a single, append-only attribute, so that the requirement format does not grow.
15. As a maintainer, I want no second attribute for the Spec path, so that requirements don't carry a path that is dead in repos without `.scratch/`.
16. As a reviewer running `/code-review`, I want a `Source:` path in a touched area file that does not exist to be flagged, so that broken traces are caught before they ship.
17. As a reviewer, I want that check to apply only to area files the range touches, so that old requirements I did not change don't produce noise.
18. As a maintainer of an existing conformed repo, I want old `Source:` entries left as written, so that the append-only rule holds and nothing is migrated.
19. As a maintainer, I want the new convention to apply only to Specs written from now on, so that adopting it costs no backfill.
20. As a user running `/conform`, I want no `docs/stories/` directory created for me, so that the repo has no empty placeholder.
21. As a developer, I want the directory to appear with the first stories file, so that its existence tells me stories have been saved.
22. As a developer committing a stories file, I want the drift check to treat it as exempt, so that I am not asked for a Requirements change for a docs-only commit.
23. As a new reader of the glossary, I want **User story** defined, so that I know it is not a requirement and is never maintained.
24. As a repo owner who already ran `/conform`, I want the new rule to reach my repo on the next `/conform` re-run, so that I do not need to edit `CLAUDE.md` by hand.
25. As a plugin maintainer, I want the templates test to check the new text, so that a slip in the installed conventions is caught before it ships to every install.
26. As a plugin maintainer, I want a seeded fault for a dangling `Source:` in the conventions trial, so that I know `/code-review` actually raises it.
27. As a plugin maintainer, I want this change sequenced after the area-creation rule, so that only one change bumps the format version at a time and the two don't collide in the same installed text.
28. As a user following the README, I want it to explain where stories are kept and that they are frozen, so that I know what to expect after `/to-spec`.

## Implementation Decisions

- **Stories file.** One file per feature, in a tracked `docs/stories/` directory, named by the same feature slug as the Spec's `.scratch/<feature>/` directory. It holds the Spec's user stories exactly as written, with a header line `Spec: <path to the Spec>`. It is written once, at the time the Spec is written, and never edited afterwards. It has no IDs, status or lifecycle.
- **Not a requirement store.** The stories file is a record of where requirements came from. The Requirements remain the only source of truth for what the system does. A story never overrides a requirement.
- **`Source:` semantics.** `Source:` stays a single, required, append-only attribute. It names the stories file when the requirement came from a Spec, and the ticket when it came from work with no Spec (a bug fix). `conform (derived from code)` is unchanged. The Spec path is reachable only through the stories file's `Spec:` header, so no second attribute is added. In a repo that discards `.scratch/`, the header may dangle, and nothing requires it to resolve.
- **Where the instruction lives.** The stories-copy step is added to rule 2 of the installed `CLAUDE.md` section, the rule that already tells the agent what to do when `/to-spec` writes a Spec. Matt's `/to-spec` is not modified. The section stays within its existing size limit and keeps its five rules.
- **Format documentation.** The installed Requirements README's description of `Source:` changes from "the Spec or ticket that wrote the requirement" to name the stories file, with the ticket as the fallback. The format version is bumped and the re-run upgrade path carries the new text to repos installed at the old version. This work is sequenced after the area-creation rule, so the version is bumped once for each change in order.
- **Review check.** The installed coding-standards text for `/code-review` gains an item: for each area file the range touches, flag a `Source:` path that does not exist. Sources of the form `conform (…)` are not paths and are skipped. Requirements the range does not touch are not checked.
- **No migration.** Existing `Source:` entries that name `.scratch/…/spec.md` are left as written. The convention applies to Specs written after it lands.
- **Lazy directory.** `/conform` installs only the `CLAUDE.md` text; it creates no `docs/stories/`. The directory appears with the first stories file.
- **Drift check unchanged.** `docs/` is already exempt in the drift check, so a stories file in a commit needs no Requirements change. No hook change is needed.
- **Glossary.** **User story** is defined in `GLOSSARY.md`: a statement of who wants a behaviour and why, written in a Spec before the work and kept unchanged afterwards as a record of where requirements came from. It is not a requirement and is never maintained. This entry is already written.
- **README.** The user guide gains a short explanation of where stories are kept and that they are frozen, and the worked example's `Source:` line is updated to the stories file.
- **ADR.** None. Stories files are cheap to drop or change later, so the "hard to reverse" test fails.

## Testing Decisions

- **What makes a good test:** it checks external behaviour: what the installed text tells an agent to do and what the review is expected to flag. It does not check the wording of prose beyond the load-bearing terms.
- **Seam 1: `tests/templates.test.sh`** (existing, fast). It checks that the installed `CLAUDE.md` rule 2 mentions the stories file and the `Spec:` header, that the README format names the stories file as the `Source:`, that the coding-standards text flags a nonexistent `Source:` path, that the section still has five rules and stays within its line limit, and that the format version is bumped.
- **Seam 2: the conventions trial** (existing, by hand). `tests/conventions-trial-seed.sh` gains one seeded fault, a requirement whose `Source:` names a stories file that does not exist, on its own commit. Reviewing the seeded range with `/code-review` must raise it. As the skill is a prompt, a hand-followed run is stated as such in the ticket, as the workflow notes describe.
- **Re-run trial:** a repo installed at the old format version is re-run with `/conform` to confirm the new rule arrives through the upgrade path, using the existing re-run check.
- `tests/drift-check.test.sh` is not changed. It is run once to confirm it still passes.
- No new seam is introduced.
- **Prior art:** the template assertions in `tests/templates.test.sh`, and the seeded-fault pattern in `tests/conventions-trial-seed.sh`.

## Out of Scope

- A living store of stories, with IDs, status or upkeep.
- Story text copied into area files, or any `Need:` attribute.
- Deriving stories for conform-derived requirements.
- Migrating existing `Source:` entries or backfilling stories for old Specs.
- Changing Matt's `/to-spec` or `/to-tickets`.
- A check that a stories file's `Spec:` header resolves.
- A check that every behaviour-changing story maps to a Requirements change. Spec-driven-workflow already covers this, and nothing here changes it.
- A formal split of stakeholder needs from system requirements.

## Further Notes

- **Sequencing.** The `conform-new-repos` Spec's ticket 01 also edits the installed `CLAUDE.md` template and bumps the format version. This feature's tickets should be blocked by that ticket, so the second change builds on the first's text and bumps from its version.
- **Requirements changes.** None. This repo does not conform itself, so it has no `docs/requirements/`. The conventions this feature changes are the plugin's product, and are verified through the templates test and the conventions trial.
- **Origin.** This came from a grilling session that began with the question of whether stories should be saved like requirements, given that they are not the source of truth. The decisions above are the settled outcome. The main correction along the way was that some repos do not keep `.scratch/`, which ruled out leaving stories only in the Spec.
