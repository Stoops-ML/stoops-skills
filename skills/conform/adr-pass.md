# ADR pass

Step 8 of `/conform`, read from `SKILL.md` (and from `rerun.md` and `no-source.md`). It brings the repo's existing ADRs to Matt's ADR format: `docs/adr/NNNN-slug.md`, with a `# Title` heading. Whether an ADR is still true is the user's call and out of scope.

**Scope.** Only `docs/adr/`. Other directories (such as `docs/decisions/`) are not searched and nothing moves between directories. If `docs/adr/` does not exist, skip the pass quietly and never create it. It runs on repos with no source too.

**In a monorepo** the pass covers the root's `docs/adr/` and every Component's `<component>/docs/adr/`, Components being those of `${CLAUDE_PLUGIN_ROOT}/skills/conform/components.md` "Rules for every step", plus any subfolder that only has a `.scratch/` (`git ls-files --cached --others --exclude-standard -- ':(top,glob)*/**/.scratch/**'`). Each folder is numbered on its own: its highest number, its duplicates and its next free number are nobody else's, and no ADR moves from one folder to another. Skip the pass only when none of these folders has a `docs/adr/`. Everything below is done per folder, then shown as one list of paths from the repo root and committed as one commit.

**Never edit** an ADR's decision, reasoning or options. Change only the filename and a missing `# Title` line. Add no Status line.

Stop first if the working tree has uncommitted changes under `docs/adr/` or to a tracked file that links to an ADR, so the ADR commit holds only this skill's changes. When `progress.md` says `State: drafted`, a lost session may have left renames half applied: show the list again from `progress.md`, finish it after approval, and commit.

## 1. Find

List the tracked files in `docs/adr/` (`git ls-files docs/adr`), top level only. For each `*.md` file:

- **Numbered**: the name starts with four digits and a hyphen. Its number never changes. Gaps are left alone.
- **Numberless**: any other name. It needs a number and a slug.
- **Untitled**: the first non-blank line is not a `# ` heading. It needs a title, numbered or not.
- **Duplicate number**: two or more files share a four-digit prefix. Report it; never fix it.

If nothing is numberless or untitled, there is nothing to change: say so, send any duplicates to "Open items", and go to "Nothing to change" in step 3.

## 2. Propose

Build the rename list:

- Numberless files get numbers starting after the highest existing number, in commit-date order (oldest first, by `git log --diff-filter=A --format=%ct -- <file>`; ties by name).
- The slug is the kebab-case of the file's existing `# Title` when it has one, otherwise of the old name without its extension.
- A missing title is derived from the filename: the slug with hyphens as spaces, first letter capitalised. Invent nothing from the body.
- Find links to each old name in tracked files (`git grep -F <old name>`, covering the path and the bare file name). Each is updated in the same commit. Two folders can hold files of one name, and a link may be relative, so take only the hits that resolve to the renamed file from the file they are in.

Show: the renames (old → new), the titles to add (file → `# Title`), the links to update (file:line), and the duplicate numbers. The user edits; iterate until they approve. Change nothing before that.

When `.scratch/conform/progress.md` exists, record it as the approval list is shown, so a resumed session shows the same one: an `## ADRs` section holding `State: drafted` and the proposed renames, titles and links, and each duplicate number as a line under `## Open items` ("ADR number NNNN is used by <file> and <file>: decide which keeps it", the files by their paths from the repo root). If the section is already there, update it.

## 3. Apply and commit

After approval: rename with `git mv`, add the titles with Edit, update the links. Check that each ADR's text below its title line is byte-identical to before (`git diff -M` shows renames and added title lines only).

When `.scratch/conform/progress.md` exists, set its `## ADRs` section to `State: reviewed`, adding the section if it is missing.

Commit on its own, after the install commit, staging and committing as in step 5 of `SKILL.md`: the ADR changes, plus `progress.md` whenever git tracks it (if `.scratch/` is ignored, say so). Every file in it is exempt (`*.md`, `.scratch/**`), so it needs no `Requirements:` trailer. Message: `Conform ADRs: fix filenames and titles`, with a body listing the renames and titles added. Then report the renames, titles added, links updated and any duplicate numbers left for the user.

**Nothing to change.** Set the state as above. When that leaves a tracked `progress.md` with uncommitted changes, commit it alone, message `Conform ADRs: nothing to change`; otherwise make no commit.

## Rerun

A second pass over conformed ADRs finds nothing and changes nothing.
