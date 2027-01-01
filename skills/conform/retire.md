# Retire legacy requirements docs

Step 9 of `/conform`, read from `SKILL.md` when the retire step is offered and accepted, or when the user asks for it. It keeps what the repo's legacy requirements docs say that no requirement covers (as ADRs or `proposed` requirements, in one commit), then deletes the docs (ADR 0002 in the plugin's `docs/adr/` says why), fixes links to them and removes `progress.md`, in a second commit. Terms (Legacy requirements doc, Legacy ID, Area, Requirement ID) are in the plugin's `GLOSSARY.md`. Stale docs that are not legacy requirements docs stay in the repo: they travel only in the follow-ups ticket (step 5).

**In a monorepo** the step covers the whole repo, by `${CLAUDE_PLUGIN_ROOT}/skills/conform/components.md` "Rules for every step": listed docs may sit in any Component, "the area files" below are those of the root and of every Component, and `docs/requirements/` and `docs/adr/` are the root's and each Component's. Step 1 draws candidates by the same rule in every folder, and reads a Component's `Source:` paths from that Component. `progress.md`, the list and the follow-ups ticket stay at the root, which records every path from the repo root. Paths written in a Component's area files are relative to it.

Stop first if the working tree has uncommitted changes to the docs on the list, to a tracked file that links to them, to an area file under `docs/requirements/` or under `docs/adr/`, so each commit holds only this step's changes. A lost session leaves state this step picks up from:

- **Uncovered sections already listed** under the doc paths in `## Legacy requirements docs` (state `drafted`, or `kept` after a decline that followed them): skip step 2's "Record", show the matches of "Sections" again (a section the user moves back joins the list), then the list as recorded, answers and targets included, and carry on at "Answers".
- **ADRs and requirements named on `→` lines** (step 3): these uncommitted files are expected. Carry on at step 3's "Write", which writes only the targets missing from disk, then commits.
- **A `- moved to <ticket>` line** under `## Open items` (step 5): the ticket is filed. Commit it if it is uncommitted (step 5's item 3), and skip step 5.
- **Deleted listed docs and the link fixes and pins of step 4**: the session was inside step 7. Show them and ask for the yes of step 6 again before committing.

## 1. The list

Read the paths under `## Legacy requirements docs` in `.scratch/conform/progress.md`.

When `progress.md` records no such section, propose a list now, with the rules of step 4's second paragraph in `SKILL.md` (the confirmed patterns are those under `## Legacy ID patterns`), plus every doc path named in a `Source:` line of the area files under `docs/requirements/`, bare or pinned (values split on `; `, ` @ <sha>` dropped), that names a doc in the sense of item 4 of "Upgrade" in `${CLAUDE_PLUGIN_ROOT}/skills/conform/rerun.md` and still exists. The user edits the list until they confirm it. A confirmed empty list ends the step: say there is nothing to retire and change nothing. Otherwise write the section, `State: pending` and the paths, before `## ADRs` (or before `## Open items` when there is no `## ADRs`).

Keep only the listed paths that still exist in the working tree; report the others as already gone.

## 2. Coverage pass

Find what the docs say that no requirement holds, and ask the user what to keep.

**Sections.** Split each listed doc into its sections, by its headings (for a binary doc such as a `.docx` or `.pdf` that can't be read, ask the user for its sections). Leave out sections with nothing to keep: a title, a table of contents, an introduction that states no behaviour or reason. A section maps to the requirements in the area files under `docs/requirements/` (every Component's too) that carry one of its Legacy IDs; a section with no Legacy ID maps to those whose `Source:` names this doc and whose behaviour it describes. A shared Legacy ID or `Source:` only finds these candidates. Read each candidate's Statement against the section: the section is covered when, between them, they state everything it says (each behaviour, condition and value). Anything missing or different is a shortfall, and the section is uncovered. Show every match (section → Requirement IDs), with the shortfall where there is one, so the user can move a wrong one back to uncovered. The rest are its uncovered sections.

**Record.** Show the uncovered sections per doc: the heading, one line on what it says (for a shortfall, what the matches leave out or state differently), the Area whose scope it fits (or "no Area"), whose Component, if it has one, is where a requirement is written, and a proposed answer:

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

**Answers.** The user answers each section: `requirement (<code>)`, `requirement (no Area)`, `ADR` or `discard`. In a monorepo `ADR` is the root's and `ADR (<component>)` is a Component's: propose the Component whose code the decision is about, and the root when it is about two or more. Replace `unanswered` with each answer in `progress.md` as it is given. Go on to step 3 once no line says `unanswered`, so every section has an answer before anything is written or deleted.

## 3. Keep: ADRs and requirements

Skip this step when no answer is `ADR` or `requirement (<code>)`. A `requirement (no Area)` answer writes nothing here; step 5 lists it.

**Targets.** Before writing any file, give each such answer its target and append it to the answer line in `progress.md`, in the order of the recorded list: `— ADR → docs/adr/0001-password-reset.md`, `— requirement (aut) → req-aut-003`.

- **ADR**: numbered and named as step 2 of `adr-pass.md` numbers a numberless ADR, the next number going to each ADR in turn, with the section's heading (Legacy IDs dropped) as its title. When `docs/adr/` doesn't exist, the first number is `0001`. An `ADR (<component>)` answer goes in `<component>/docs/adr/`, numbered on its own in that folder.
- **requirement (`<code>`)**: the next free Requirement ID in that Area's area file: one above the highest `nnn` among its headings, retired ones included.

**Write.** For each target not yet on disk (all of them, unless resuming), read the section from the committed doc and pin it as `draft-area.md`'s Source rule says:

- **ADR**: create the target's `docs/adr/` if it is missing. The file holds `# <title>`, the section's text below its heading as written (Legacy ID tokens kept), then a line `Drawn from <path> @ <sha>, section "<heading>".`
- **requirement**: stating what the section says and its matches don't, appended to the area file in the README's format: `Status: proposed`, `Verification: test: TBD`, and Rationale, Source and Legacy ID as in `draft-area.md`'s Draft rules (in a Component, the `Source:` path relative to it; a `Drawn from` line keeps the path from the repo root).

**Commit** the new ADRs and area files on their own, staging and committing as in step 5 of `SKILL.md`; leave `progress.md` unstaged. Every file is exempt (`*.md`), so no trailer. Message: `Keep uncovered sections of legacy requirements docs`, with a body listing each ADR and Requirement ID and the doc section it came from. When every target is already committed, there is nothing to commit: go on to step 4.

## 4. Links

Find links to each listed doc in tracked files: `git grep -n -F <file name>` (the bare file name, which also catches relative links such as `../specs/auth.md`), run from the repo root so that every Component is searched, keeping the hits that resolve to the listed path from the file they are in (a path on a `Source:` line of a Component's area file resolves from the Component). Leave out `progress.md` (step 7 removes it), the listed docs themselves, and mentions already pinned as `<path> @ <sha>` (such as `Source:` lines, and step 3's `Drawn from` lines).

Propose one fix per link, whichever leaves the reader somewhere useful:

- **Pinned path**: the link becomes plain text naming `` `<path> @ <sha>` ``, `<sha>` being `git rev-parse HEAD` (the last commit holding the doc) and `<path>` running from the repo root (on a `Source:` line, from its Component, as the other paths there do), with a note that the doc was deleted, so the reader knows to use `git show`.
- **The requirement or ADR that replaced it**: a link to the area file under `docs/requirements/` naming the Requirement ID, or to the ADR, when one requirement, Area or ADR (step 3's included, in whichever Component) now holds what the link pointed at.

A bare value on a `Source:` line naming a listed doc counts as a link: its fix is the pin of item 4 of "Upgrade" in `rerun.md` (the commit that added that line).

Legacy ID tokens (such as `AUTH-12`) are not links: they stay as written everywhere, since they trace through the requirements that carry them.

Show the links (file:line, current text, proposed fix). The user edits the fixes; iterate until they approve. The fixes are applied in step 7.

## 5. Follow-ups ticket

The ticket carries what must outlive `progress.md`:

- **New requirements**: each `requirement (<code>)` answer, as Requirement ID, title and area file, to be implemented.
- **Needs an Area**: each `requirement (no Area)` answer, as doc section and `<path> @ <sha>`, flagged as needing an Area before it can be written.
- **Open items**: the items left in `## Open items` (stale docs, gap and bug issues, unresolved conflicts, duplicate ADR numbers), each as it stood, except that every path naming a listed doc is written as `` `<path> @ <sha>` ``, with `<sha>` as in step 4's pinned path. Step 4's link scan doesn't read this ticket, so a bare path here would dangle once step 7 deletes the doc. A path already in backticks keeps one pair. Legacy ID tokens, paths to other files and the rest of the item stay as written.

Skip the ticket when all three are empty (`## Open items` holding only `- none yet` or `- moved to …` lines counts as empty).

1. File it in the tracker and with the label that step 1 of `SKILL.md` gives. In the local-markdown tracker that is a new file under `.scratch/conform/issues/`, numbered after the highest one there, with a `Status: needs-triage` line, the title `Conform follow-ups`, and the three lists under their names.
2. In `progress.md`, replace the moved open items under `## Open items` (or `- none yet`) with one line, `- moved to <ticket path or link>`. Write it even when no open item moved, so a resumed session doesn't file the ticket twice.
3. Commit the ticket file on its own, staging and committing as in step 5 of `SKILL.md` (it is exempt, so no trailer); message `File conform follow-ups`. Skip the commit when git ignores the file, and say so.

## 6. Approval

Show the final list of files the delete commit removes: each listed doc, then `progress.md` (or say it is untracked and will be deleted from disk). Below it, the link fixes from step 4 that the same commit applies. Ask for an explicit yes to that list. Only a yes goes on to step 7; after an edit, show the new list and ask again. Any other answer ends the step with the state as it is, so step 9 is offered again on the next run. This holds on every path through the step, including a resumed session.

## 7. Delete and commit

After the yes, in one commit:

1. `git rm` each listed doc.
2. Apply the approved link fixes, pins included.
3. `git rm -f .scratch/conform/progress.md` when git tracks it (`-f` because its uncommitted changes are expected). When git ignores it, delete the file and say so.
4. Decide the trailer: a staged path is exempt when it matches a `DEFAULT_EXEMPT` pattern in `${CLAUDE_PLUGIN_ROOT}/hooks/drift-check.sh` (its test-file patterns are in `${CLAUDE_PLUGIN_ROOT}/lib/test-patterns.gitignore`) or a pattern in `docs/requirements/.drift-ignore` (gitignore syntax). In a monorepo it is also exempt when it is under a `.scratch/` or a conformed Component's `docs/`, or when it matches a pattern in the `.drift-ignore` of the Component it belongs to, read relative to that Component. When every staged path is exempt, use no trailer. When any is not (a `.pdf` at the root, a `.docx` outside `docs/`), end the message with `Requirements: unchanged — legacy requirements docs retired`.
5. Stage the link fixes and commit as in step 5 of `SKILL.md`. Message: `Retire legacy requirements docs`, with a body listing the deleted files, then the files whose links changed.

Then report: the sections kept (ADRs and requirements) and discarded, the docs deleted, the links fixed, the ticket filed, and that the repo is fully conformed (with `progress.md` gone, a re-run has nothing to offer).

## Decline

When the user declines the offer, set the section's line to `State: kept` in `progress.md`, keep the file and any uncovered sections recorded under the doc paths, and make no commit.
