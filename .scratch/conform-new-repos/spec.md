Status: ready-for-agent

# Conform new repos

## Problem Statement

The README says a new repo "goes straight to its first idea" and skips `/conform`. But `/conform` is the only thing that installs the Requirements conventions: the `CLAUDE.md` section that `/to-spec`, `/to-tickets` and `/implement` follow, the `CODING_STANDARDS.md` section for `/code-review`, and the `docs/requirements/README.md` file that switches the drift check on. A user who follows the README in a new repo gets none of it: no requirements are written and nothing enforces them. `/whats-next` already disagrees with the README, because it recommends `/conform` for any repo without `docs/requirements/README.md`. Separately, nothing tells a skill how to create an Area when a requirement fits none, which a new repo (with zero Areas) hits on its first Spec and an existing repo hits when it adds a module.

## Solution

Every repo, new or existing, runs `/conform` right after `/setup-matt-pocock-skills`. In a repo with no source, `/conform` does only the install commit and tells the user what happens next. The installed `CLAUDE.md` rules gain a rule for creating Areas on demand, with the user's approval. The README and flowchart describe one path for all repos, and say how a scaffold commit passes the drift check.

## User Stories

1. As a user starting a new repo, I want to run `/conform` after Matt's setup, so that the Requirements conventions are installed before my first idea.
2. As a new-repo user, I want `/conform` to notice there is no source and skip proposing Areas, `.drift-ignore` patterns and Legacy IDs, so that I am not asked questions with no answers.
3. As a new-repo user, I want the install to be a single commit, so that the repo history shows exactly when the conventions arrived.
4. As a new-repo user, I want the Area table in `docs/requirements/README.md` to start empty (header row only), so that Areas appear only when real behaviour does.
5. As a new-repo user, I want `.drift-ignore` to have a header comment and no pending-areas block, so that there is nothing to review before the drift check applies.
6. As a new-repo user, I want no `.scratch/conform/progress.md`, so that `/conform` re-runs treat my repo as fully conformed.
7. As a new-repo user, I want the post-install report to say the drift check is on now and that my first commit staging source needs a requirements change, so that the first block does not surprise me.
8. As a new-repo user, I want the report to say `/to-spec` will propose my first Area, so that I know what to do next.
9. As a user committing a scaffold (such as `npm init`) before any idea, I want the README to say that the `Requirements: unchanged — <reason>` trailer lets it through, so that I am not stuck without an Area.
10. As a user, I want no new exemption added to the drift check for scaffolds, so that the existing trailer stays the single escape hatch.
11. As a user writing a Spec, I want `/to-spec` to propose a new Area (code, name, scope) in the same message as its requirements when none fits, so that I approve both together.
12. As a user fixing a bug that fits no Area, I want `/implement` to propose the Area the same way, so that bug fixes follow the same rule.
13. As a user, I want an Area to be created only after I approve it, so that Areas are never made silently.
14. As a user, I want the Area's table row and area file created in the same commit as its first requirement, so that the README table and the files never disagree.
15. As an existing-repo user adding a module, I want the same Area-creation rule, so that new modules get Areas without re-running `/conform`.
16. As a user re-running `/conform` on a no-source repo, I want it to say there is nothing to do, so that re-runs are harmless.
17. As a user re-running `/conform` after the installed text changes, I want the `CLAUDE.md` section refreshed as it is today, so that upgrades still work for new-repo installs.
18. As a user reading the README, I want step 1 to say every repo runs `/conform` after Matt's setup, so that the instructions match the tooling.
19. As a user reading the flowchart, I want no separate "new repo" bypass of `/conform`, so that the picture matches the text.
20. As a user running `/whats-next` in a fresh repo, I want it to recommend `/conform` as it does today, so that the tool and the README agree.
21. As a maintainer, I want the glossary to define Conform as covering repos with no source, so that the vocabulary matches the behaviour.
22. As a maintainer, I want the no-source path covered by a repeatable trial, so that a later change cannot silently break it.

## Implementation Decisions

- **One installer.** `/conform` stays the only skill that installs the conventions. There is no separate new-repo skill.
- **No-source test.** A repo has no source when it has zero tracked paths that are non-exempt under the drift check's default exempt patterns. The same list `/conform` already reads when proposing Areas defines it. A repo with only docs and config counts as new. No flag or question is involved.
- **Skipped steps.** For a no-source repo `/conform` skips the Area proposal, `.drift-ignore` proposal, Legacy ID scan and the Area drafting step, and goes to the install.
- **Install contents with no Areas.**
  - The `CLAUDE.md` section, the `CODING_STANDARDS.md` section and the requirements README are written as they are today.
  - The requirements README's Area table has its header row and no rows.
  - `.drift-ignore` has a header comment only; the final "conform: pending areas" block is omitted.
  - No `.scratch/conform/progress.md` is written. The re-run logic already treats "README exists, no progress file" as fully conformed, so no change to re-runs is needed.
  - The install is still one commit, with the README written last.
- **Post-install report.** The no-source report says: the drift check is on now; the first commit that stages source needs a requirements change (or the unchanged trailer); `/to-spec` proposes the first Area when the first idea reaches it. It replaces the "Areas are all pending, so nothing is blocked" wording, which is untrue here. The existing report stays for repos with source.
- **Area creation rule.** The `CLAUDE.md` template gains a rule: when a new requirement fits no existing Area, `/to-spec` (and `/implement` for work with no Spec) proposes an Area (three-letter code, name, one-line scope) together with the requirements, and creates it only after approval. Creating it means adding a row to the requirements README's Area table and creating the area file, in the same commit as the first requirement written into it. This applies to every conformed repo.
- **Scaffold commits.** No change to the drift check. The README documents that a scaffold commit uses the existing `Requirements: unchanged — <reason>` trailer.
- **Docs.** README step 1 is reworded so every repo runs `/conform`; the flowchart drops the dotted "new repo" bypass. `/whats-next` is unchanged. The glossary's Conform entry is already updated.
- **Format version.** The installed text changes (the new rule), so the template's format version is bumped and the existing upgrade path in re-runs applies to already-conformed repos.

## Testing Decisions

- A good test checks externally visible results: the installed files and their content, and the skill's links. It does not check how the skill's prose is worded beyond the facts a user relies on.
- **Seam 1, `tests/templates.test.sh`** (existing, fast): the `CLAUDE.md` template carries the Area-creation rule; the requirements README template renders with an empty Area table; `skills/conform/SKILL.md` has the no-source branch and its new report, and its links to the templates resolve.
- **Seam 2, the `/conform` trial** (existing, run by hand as in `docs/agents/workflow.md`): one new case, a scratch repo with no source. `tests/conform-trial-setup.sh` gains an `--empty` mode. `tests/conform-trial-check.sh` gains a mode that checks: a single install commit; header-only Area table; no pending block in `.drift-ignore`; no `progress.md`; and a re-run that changes nothing. The trial is followed by hand when a nested `claude -p` run is refused, saying so in the ticket.
- **Seam 3, `tests/drift-check.test.sh`** (existing, slow): no new cases. It is run once to confirm nothing regressed.
- Prior art: `conform-trial-check.sh` and `conform-rerun-check.sh` for the mechanical checks; `templates.test.sh` for template and link checks.
- The README and flowchart edits are not tested beyond the existing README structure check.

## Out of Scope

- Any change to the drift check hook or its exempt patterns.
- Changing how `/conform` drafts Areas for repos that have source.
- Automatic Area creation without user approval.
- A separate installer or init skill.
- Changes to `/whats-next`'s decision table.
- Conforming this repo itself (ticket 11 settled that it does not).

## Further Notes

- Origin: a user question showed the README saying a new repo needs nothing, while the installer is `/conform`. The design was settled by a grilling session (Q1 to Q7); the answers are recorded above.
- This Spec has no `## Requirements changes` section because this repo does not conform itself.
- Ticket suggestion for `/to-tickets`: (1) `/conform` no-source branch, install contents and report; (2) Area-creation rule in the `CLAUDE.md` template, with the format version bump; (3) README and flowchart; (4) the no-source trial and its checks.
