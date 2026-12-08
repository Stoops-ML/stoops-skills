# Retire legacy requirements docs

Step 9 of `/conform`, read from `SKILL.md` when the retire step is offered and accepted, or when the user asks for it. It keeps what the repo's legacy requirements docs say that no requirement covers (as ADRs or `proposed` requirements, in one commit), then deletes the docs (ADR 0002 in the plugin's `docs/adr/` says why), fixes links to them and removes `progress.md`, in a second commit. Terms (Legacy requirements doc, Legacy ID, Area, Requirement ID) are in the plugin's `GLOSSARY.md`. Stale docs that are not legacy requirements docs stay in the repo: they travel only in the follow-ups ticket (step 5).

Stop first if the working tree has uncommitted changes to the docs on the list, to a tracked file that links to them, to an area file under `docs/requirements/` or under `docs/adr/`, so each commit holds only this step's changes. Two exceptions, each meaning a lost session stopped partway:

- ADRs and requirements named on `→` lines in `progress.md` (step 3): go to step 3's commit.
- Deleted listed docs and the link fixes and pins of step 4: the session was inside step 7. Show them and ask for the yes of step 6 again before committing.

## 1. The list

Read the paths under `## Legacy requirements docs` in `.scratch/conform/progress.md`.

When `progress.md` records no such section, propose a list now, with the rules of step 4's second paragraph in `SKILL.md` (the confirmed patterns are those under `## Legacy ID patterns`), plus every doc path named in a `Source:` line of the area files under `docs/requirements/`, bare or pinned (` @ <sha>` dropped), that names a doc in the sense of item 4 of "Upgrade" in `${CLAUDE_PLUGIN_ROOT}/skills/conform/rerun.md` and still exists. The user edits the list until they confirm it. A confirmed empty list ends the step: say there is nothing to retire and change nothing. Otherwise write the section, `State: pending` and the paths, before `## ADRs` (or before `## Open items` when there is no `## ADRs`).

Keep only the listed paths that still exist in the working tree; report the others as already gone.

## 2. Coverage pass

Find what the docs say that no requirement holds, and ask the user what to keep. When the section already says `State: drafted`, a lost session recorded the list: skip to "Answers" and show it as recorded, answers included.

**Sections.** Split each listed doc into its sections, by its headings (for a binary doc such as a `.docx` or `.pdf` that can't be read, ask the user for its sections). Leave out sections with nothing to keep: a title, a table of contents, an introduction that states no behaviour or reason. A section is covered when a requirement in an area file under `docs/requirements/` carries one of its Legacy IDs, or names this doc in its `Source:` and states the section's behaviour. The rest are its uncovered sections.

**Record.** Show the uncovered sections per doc: the heading, one line on what it says, the Area whose scope it fits (or "no Area"), and a proposed answer:

- **requirement**: it states behaviour the system should have;
- **ADR**: it states a decision or the reason for one;
- **discard**: it describes behaviour that was dropped or is obsolete.

As the list is shown, set the section to `State: drafted` and write each uncovered section under its doc's path, indented, with `unanswered`:

```markdown
## Legacy requirements docs

State: drafted

- docs/specs/auth.md
  - AUTH-14: Password reset — unanswered
```

A doc with no uncovered section gets one line, `  - no uncovered sections`.

**Answers.** The user answers each section: `requirement (<code>)`, `requirement (no Area)`, `ADR` or `discard`. Replace `unanswered` with each answer in `progress.md` as it is given. Go on to step 3 once no line says `unanswered`; until then, nothing is written or deleted.

## 3. Keep: ADRs and requirements

Skip this step when no answer is `ADR` or `requirement (<code>)`. A `requirement (no Area)` answer writes nothing here; step 5 lists it.

Read each section from the committed doc. If the doc has uncommitted changes, ask the user to commit them first. The pin `<sha>` below is `git rev-parse HEAD` at that read.

- **ADR**: `docs/adr/NNNN-slug.md` in the format the ADR pass (step 8, `adr-pass.md`) enforces. `NNNN` is one above the highest four-digit prefix in `docs/adr/`; when `docs/adr/` doesn't exist, create it and start at `0001`. Several ADRs take consecutive numbers in the order of the list. The title is the section's heading without its Legacy IDs, and the slug is its kebab-case. The body is the section's text as written (Legacy ID tokens kept), then a line `Drawn from <path> @ <sha>, section "<heading>".`
- **requirement (`<code>`)**: one requirement appended to that Area's area file, in the README's format, its ID one above the highest `nnn` among the file's headings (retired ones included). `Status: proposed`, `Verification: test: TBD`, and Rationale, Source and Legacy ID as in `draft-area.md`'s Draft rules, the Source being `<path> @ <sha>`.

After writing each one, append its target to the answer line in `progress.md`: `— ADR → docs/adr/0001-password-reset.md`, `— requirement (aut) → req-aut-003`.

Commit the new ADRs and area files on their own, staging and committing as in step 5 of `SKILL.md`; leave `progress.md` unstaged. Every file is exempt (`docs/**`), so no trailer. Message: `Keep uncovered sections of legacy requirements docs`, with a body listing each ADR and Requirement ID and the doc section it came from. A resumed session whose `→` targets are already committed goes on to step 4.

## 4. Links

Find links to each listed doc in tracked files: `git grep -n -F <file name>` (the bare file name, which also catches relative links such as `../specs/auth.md`), keeping the hits that resolve to the listed path from the file they are in. Leave out `progress.md` (step 7 removes it), the listed docs themselves, and mentions already pinned as `<path> @ <sha>` (such as `Source:` lines, and step 3's `Drawn from` lines).

Propose one fix per link, whichever leaves the reader somewhere useful:

- **Pinned path**: the link becomes plain text naming `` `<path> @ <sha>` ``, `<sha>` being `git rev-parse HEAD` (the last commit holding the doc), with a note that the doc was deleted, so the reader knows to use `git show`.
- **The requirement or ADR that replaced it**: a link to the area file under `docs/requirements/` naming the Requirement ID, or to the ADR, when one requirement, Area or ADR (step 3's included) now holds what the link pointed at.

A bare `Source:` line naming a listed doc counts as a link: its fix is the pin of item 4 of "Upgrade" in `rerun.md` (the commit that added that line).

Legacy ID tokens (such as `AUTH-12`) are not links: they stay as written everywhere, since they trace through the requirements that carry them.

Show the links (file:line, current text, proposed fix). The user edits the fixes; iterate until they approve. The fixes are applied in step 7.

## 5. Follow-ups ticket

The ticket carries what must outlive `progress.md`:

- **New requirements**: each `requirement (<code>)` answer, as Requirement ID, title and area file, to be implemented.
- **Needs an Area**: each `requirement (no Area)` answer, as doc section and `<path> @ <sha>`, flagged as needing an Area before it can be written.
- **Open items**: the items left in `## Open items` (stale docs, gap and bug issues, unresolved conflicts, duplicate ADR numbers), each as it stood.

Skip the ticket when all three are empty (`## Open items` holding only `- none yet` or `- moved to …` lines counts as empty).

1. File it in the tracker `docs/agents/issue-tracker.md` describes, with the role label from `docs/agents/triage-labels.md` for `needs-triage`. In the local-markdown tracker that is a new file under `.scratch/conform/issues/`, numbered after the highest one there, with a `Status: needs-triage` line, the title `Conform follow-ups`, and the three lists under their names.
2. In `progress.md`, replace the moved open items with one line, `- moved to <ticket path or link>`, so a resumed session doesn't file them twice.
3. Commit the ticket file on its own, staging and committing as in step 5 of `SKILL.md` (it is exempt, so no trailer); message `File conform follow-ups`. Skip the commit when git ignores the file, and say so. A resumed session that finds a `moved to` line naming an uncommitted ticket file commits it now.

## 6. Approval

Show the final list of files the delete commit removes: each listed doc, then `progress.md` (or say it is untracked and will be deleted from disk). Below it, the link fixes from step 4 that the same commit applies. Ask for an explicit yes to that list. Only a yes goes on to step 7; after an edit, show the new list and ask again. Any other answer ends the step with the state as it is, so step 9 is offered again on the next run. This holds on every path through the step, including a resumed session.

## 7. Delete and commit

After the yes, in one commit:

1. `git rm` each listed doc.
2. Apply the approved link fixes, pins included.
3. `git rm -f .scratch/conform/progress.md` when git tracks it (`-f` because its uncommitted changes are expected). When git ignores it, delete the file and say so.
4. Decide the trailer: a staged path is exempt when it matches a `DEFAULT_EXEMPT` pattern in `${CLAUDE_PLUGIN_ROOT}/hooks/drift-check.sh` or a pattern in `docs/requirements/.drift-ignore` (gitignore syntax). When every staged path is exempt, use no trailer. When any is not (a `.pdf` at the root, a `.docx` outside `docs/`), end the message with `Requirements: unchanged — legacy requirements docs retired`.
5. Stage the link fixes and commit as in step 5 of `SKILL.md`. Message: `Retire legacy requirements docs`, with a body listing the deleted files, then the files whose links changed.

Then report: the sections kept (ADRs and requirements) and discarded, the docs deleted, the links fixed, the ticket filed, and that the repo is fully conformed (with `progress.md` gone, a re-run has nothing to offer).

## Decline

When the user declines the offer, set the section's line to `State: kept` in `progress.md`, keep the file, and make no commit.
