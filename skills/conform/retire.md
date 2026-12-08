# Retire legacy requirements docs

Step 9 of `/conform`, read from `SKILL.md` when the retire step is offered and accepted, or when the user asks for it. It deletes the repo's legacy requirements docs (ADR 0002 in the plugin's `docs/adr/` says why), fixes links to them and removes `progress.md`, in one commit. Terms (Legacy requirements doc, Legacy ID, Area) are in the plugin's `GLOSSARY.md`. Stale docs that are not legacy requirements docs stay in the repo: they travel only in the follow-ups ticket (step 3).

Stop first if the working tree has uncommitted changes to the docs on the list or to a tracked file that links to them, so the delete commit holds only this step's changes. One exception: changes this step makes itself (deleted listed docs, the link fixes and pins of step 2) mean a lost session was inside step 5 when it stopped; show them and ask for the yes of step 4 again before committing.

## 1. The list

Read the paths under `## Legacy requirements docs` in `.scratch/conform/progress.md`.

When `progress.md` records no such section, propose a list now, with the rules of step 4's second paragraph in `SKILL.md` (the confirmed patterns are those under `## Legacy ID patterns`), plus every doc path named in a `Source:` line of the area files under `docs/requirements/`, bare or pinned (` @ <sha>` dropped), that names a doc in the sense of item 4 of "Upgrade" in `${CLAUDE_PLUGIN_ROOT}/skills/conform/rerun.md` and still exists. The user edits the list until they confirm it. A confirmed empty list ends the step: say there is nothing to retire and change nothing. Otherwise write the section, `State: pending` and the paths, before `## ADRs` (or before `## Open items` when there is no `## ADRs`).

Keep only the listed paths that still exist in the working tree; report the others as already gone.

## 2. Links

Find links to each listed doc in tracked files: `git grep -n -F <file name>` (the bare file name, which also catches relative links such as `../specs/auth.md`), keeping the hits that resolve to the listed path from the file they are in. Leave out `progress.md` (step 5 removes it), the listed docs themselves, and `Source:` lines that already end in ` @ <sha>`.

Propose one fix per link, whichever leaves the reader somewhere useful:

- **Pinned path**: the link becomes plain text naming `` `<path> @ <sha>` ``, `<sha>` being `git rev-parse HEAD` (the last commit holding the doc), with a note that the doc was deleted, so the reader knows to use `git show`.
- **The requirement that replaced it**: a link to the area file under `docs/requirements/` naming the Requirement ID, when one requirement (or one Area) now holds what the link pointed at.

A bare `Source:` line naming a listed doc counts as a link: its fix is the pin of item 4 of "Upgrade" in `rerun.md` (the commit that added that line).

Legacy ID tokens (such as `AUTH-12`) are not links: they stay as written everywhere, since they trace through the requirements that carry them.

Show the links (file:line, current text, proposed fix). The user edits the fixes; iterate until they approve. The fixes are applied in step 5.

## 3. Follow-ups ticket

Read `## Open items` in `progress.md`. The items left there (stale docs, gap and bug issues, unresolved conflicts, duplicate ADR numbers) move into one ticket, so they outlive `progress.md`. Skip the ticket when the section holds only `- none yet` or `- moved to …` lines.

1. File it in the tracker `docs/agents/issue-tracker.md` describes, with the role label from `docs/agents/triage-labels.md` for `needs-triage`. In the local-markdown tracker that is a new file under `.scratch/conform/issues/`, numbered after the highest one there, with a `Status: needs-triage` line, the title `Conform follow-ups`, and each item as it stood in `progress.md`.
2. In `progress.md`, replace the moved items with one line, `- moved to <ticket path or link>`, so a resumed session doesn't file them twice.
3. Commit the ticket file on its own, staging and committing as in step 5 of `SKILL.md` (it is exempt, so no trailer); message `File conform follow-ups`. Skip the commit when git ignores the file, and say so. A resumed session that finds a `moved to` line naming an uncommitted ticket file commits it now.

## 4. Approval

Show the final list of files the delete commit removes: each listed doc, then `progress.md` (or say it is untracked and will be deleted from disk). Below it, the link fixes from step 2 that the same commit applies. Ask for an explicit yes to that list. Only a yes goes on to step 5; after an edit, show the new list and ask again. Any other answer ends the step with the state as it is, so step 9 is offered again on the next run. This holds on every path through the step, including a resumed session.

## 5. Delete and commit

After the yes, in one commit:

1. `git rm` each listed doc.
2. Apply the approved link fixes, pins included.
3. `git rm -f .scratch/conform/progress.md` when git tracks it (`-f` because its uncommitted changes are expected). When git ignores it, delete the file and say so.
4. Decide the trailer: a staged path is exempt when it matches a `DEFAULT_EXEMPT` pattern in `${CLAUDE_PLUGIN_ROOT}/hooks/drift-check.sh` or a pattern in `docs/requirements/.drift-ignore` (gitignore syntax). When every staged path is exempt, use no trailer. When any is not (a `.pdf` at the root, a `.docx` outside `docs/`), end the message with `Requirements: unchanged — legacy requirements docs retired`.
5. Stage the link fixes and commit as in step 5 of `SKILL.md`. Message: `Retire legacy requirements docs`, with a body listing the deleted files, then the files whose links changed.

Then report: the docs deleted, the links fixed, the ticket filed, and that the repo is fully conformed (with `progress.md` gone, a re-run has nothing to offer).

## Decline

When the user declines the offer, set the section's line to `State: kept` in `progress.md`, keep the file, and make no commit.
