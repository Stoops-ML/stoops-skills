# Re-runs

Step 7 of `/conform`, read from `SKILL.md` when `docs/requirements/README.md` already exists. Terms are in the plugin's `GLOSSARY.md`; installed text lives in `${CLAUDE_PLUGIN_ROOT}/templates/`. In a repo with Components, also read "Rules for every step" in `${CLAUDE_PLUGIN_ROOT}/skills/conform/components.md`: an Area's table row, area file and pending block are those of its own folder.

When `.scratch/conform/move.md` exists, a move was cut short: follow "Resume" in `${CLAUDE_PLUGIN_ROOT}/skills/conform/move.md` before anything else.

Stop first if the working tree has uncommitted changes to the instructions file, `CODING_STANDARDS.md`, `docs/requirements/README.md` or `.drift-ignore` (the root's or a Component's), so the re-run commit holds only this skill's changes. A `drafted` Area's own draft file and `progress.md` are expected to be uncommitted; the draft stays that way.

## Which case

- **Partly conformed**: either `.scratch/conform/progress.md` lists at least one Area that is not `reviewed` (`pending` or `drafted`), or a `docs/requirements/.drift-ignore`, the root's or a Component's, still has a `# conform: pending areas` block with an Area comment (`# <code>: <name>`).
- **Fully conformed**: the README exists, and neither test above holds.

**Lost progress file.** If a pending block has Areas but `progress.md` is missing, rebuild it first from every `.drift-ignore`, the root's and each Component's (`git ls-files -- ':(top,glob)**/docs/requirements/.drift-ignore'`): one `pending` line per Area in their blocks (code, name and `paths:` from its comment and path lines, and `component:` for an Area from a Component's file), `Format version:` from the README marker, no Legacy ID patterns, and `## Open items` saying "progress file rebuilt from .drift-ignore; Legacy ID patterns need re-asking". Ask the user for the order and for the Legacy ID patterns (step 4 of `SKILL.md`), then continue as partly conformed. Area files already in its folder's `docs/requirements/` for a listed Area mean it was drafted: mark it `drafted`.

Compare format versions. The repo's is in the `<!-- stoops-skills:format vN -->` marker of `docs/requirements/README.md`; the plugin's is in the same marker of `${CLAUDE_PLUGIN_ROOT}/templates/requirements-readme.md`. A repo version that is missing or higher than the plugin's: say so and stop without changes.

## New Components and the move

Both cases offer this, once the conventions are at the plugin's version (after "Partly conformed" step 4, or the upgrade) and before the ADR pass: follow `${CLAUDE_PLUGIN_ROOT}/skills/conform/move.md`. It is its own commit. In a repo that names no subfolder for a Component, it says nothing.

## Partly conformed

1. **Refresh the conventions.** Replace the `CLAUDE.md` section (instructions file named by the setup check), from the `<!-- stoops-skills:requirements -->` line to the `<!-- /stoops-skills:requirements -->` line inclusive, with `${CLAUDE_PLUGIN_ROOT}/templates/claude-md-section.md`. Match the file's line endings. If the markers are missing, add the section as the install does. If the format version is behind, also do "Upgrade" below.
2. **Report progress** from `progress.md`: Areas reviewed out of the total, each Area with its state, the gap count (sum of the verification-gaps issues listed under `## Open items`, or the number of requirements still `approved` or `proposed` with `test: TBD` in reviewed area files when the issues aren't listed), and the open items.
3. **Offer plan changes to pending Areas only.** Ask whether the user wants to split, merge or extend any `pending` Area (or add a new one), and show the Area list again. Reviewed Areas keep their code, name, file and paths; a `drafted` Area is left as it is unless the user asks. For each change, update in the same edit:
   - `progress.md`: the Area's line, its `paths:` and the order. Splitting gives new codes (`[a-z]{3}`, unique across all Areas, including retired ones); merging keeps one code and retires nothing that was reviewed.
   - the README area table rows (code, name, file, scope, and paths when the table has a `Paths` column), file names unique and lowercase kebab-case. Don't create area files yet.
   - the `# conform: pending areas` block in `.drift-ignore`, so each pending Area's `# <code>: <name>` comment and path lines match `progress.md`.
   - Coverage: every non-exempt tracked path is in exactly one Area or in the ignored list (see step 2 of `SKILL.md`; exempt paths are the `DEFAULT_EXEMPT` in `${CLAUDE_PLUGIN_ROOT}/hooks/drift-check.sh`, with the test-file patterns in `${CLAUDE_PLUGIN_ROOT}/lib/test-patterns.gitignore`). Show any path matched by none or by two, and fix it. Paths that moved into a pending Area must leave the Area they came from, and paths of a reviewed Area are never given to another.
4. **Commit** what changed (one commit, stage and commit in separate commands, no paths and no `-a`; every file is exempt, so no trailer). Message: `Refresh conform conventions` or `Re-plan pending conform Areas` as fits, with a body naming what changed. If nothing changed, skip the commit.
5. **ADR pass.** Run step 8 (`${CLAUDE_PLUGIN_ROOT}/skills/conform/adr-pass.md`). It is its own commit, after the one above.
6. **Retire offer.** Check step 9's "When to offer" in `SKILL.md`.
7. **Continue** with step 6 for the next `pending` Area in the agreed order (or the `drafted` one a lost session left), or the Area the user names. The user may stop here and continue in a later session.

## Fully conformed

- **Equal format version**: change nothing in the conventions, make no commit for them, and say the repo's conventions are already at the plugin's version (`vN`). There is no coverage sweep, no Area review and no `CLAUDE.md` rewrite. Then run the ADR pass (step 8); on conformed ADRs it finds nothing and changes nothing.
- **Repo version behind**: upgrade (below), then run the ADR pass in its own commit. This is how a repo conformed at v3 gets the ADR pass. Never ask about Areas, but for the offer in "New Components and the move".

In both, check step 9's "When to offer" in `SKILL.md` last.

## Upgrade

Do these, then commit once (`Upgrade stoops-skills conventions to vN`, body listing what changed). When the upgrade is part of a partly conformed re-run, this is the one commit: skip "Partly conformed" step 4 for these files.

1. **README format part.** Replace everything from the `<!-- stoops-skills:format vOLD -->` line to the `<!-- /stoops-skills:format -->` line inclusive with the same span from the plugin's template, which carries the new marker. Leave the area table, `Retired area codes…` line and `## Conventions` exactly as they are, whatever the template says there (item 6 adds the table's paths).
2. **`CLAUDE.md` section**: replace between its markers as in "Partly conformed", step 1.
3. **`CODING_STANDARDS.md` `## Requirements`**: never overwrite it. Compare the file's `## Requirements` section (to the next `##` heading or end of file) with `${CLAUDE_PLUGIN_ROOT}/templates/coding-standards-requirements.md`. If they differ, show the diff, explain what changed, and ask whether to apply the plugin's text, keep the user's, or merge by hand. Apply only on a yes, and only to that section. If they are identical, say so and write nothing. If the file has no such section, or doesn't exist, follow `SKILL.md` step 5, item 2, asking before you create the file too. This file may be changed after the upgrade commit if the user answers later; commit it alone as `Update CODING_STANDARDS Requirements section`.

4. **Pin doc `Source:` entries**, when the repo's version read before item 1 was below v5. Work on the committed area files under `docs/requirements/`; a `drafted` Area's uncommitted file is left alone, as above. A `Source:` line may hold several values separated by `; `; judge each. Find the values that are a bare doc path in the README's `Source` rule: one path, no ` @ `, naming a doc that is not a stories file, Spec or ticket (`conform (derived from code)` is not a path). Take those naming a legacy requirements doc listed under `## Legacy requirements docs` in `progress.md`, or, when `progress.md` records no such list, every one. For each value taken:
   - `<sha>` is the commit that added that line, which is when the doc was read: `git blame --porcelain -L <n>,<n> HEAD -- <area file>`, the first word of its output, with `<n>` the line's number. Blame rather than `git log -S`: many requirements share the same `Source:` text, and each needs the commit that added its own line.
   - Check that `git show <sha>:./<path>`, run from the repo root (a repo this old keeps every area file there), succeeds. If it does, append ` @ <sha>` (the full sha) to the value, keeping the line's ending. If it doesn't, leave the value bare.

   Then confirm no value on a `Source:` line in the area files (values are separated by `; `) holds ` @ ` twice.

5. **`.scratch/conform/progress.md`**, when it exists: set its `Format version:` line to the new version. The upgrade commit takes the file whenever git tracks it; if `.scratch/` is ignored, say so.

6. **Area paths**, when the README's area table has no `Paths` column. Add the column, then fill it for every Area the table lists, so this needs no `progress.md`. A retired Area's cell stays empty.
   - **Propose** each Area's paths in the form step 2 of `SKILL.md` gives. Start from its `paths:` line in `progress.md` or its lines in the pending block, where there are any; otherwise from the code its area file's requirements and their tests point to. Check either against the tracked files, since code moves.
   - **Check** the proposal's coverage as step 2 of `SKILL.md` says, with one difference: a path no Area claims is allowed here, so list those. `MSYS_NO_PATHCONV=1 git ls-files -c -i --exclude='<pattern>'` lists what a pattern matches (the variable stops Git Bash rewriting a leading `/`). Fix the rest before showing the proposal.
   - **Ask.** Show code, name and proposed paths, and wait for the answer before committing. Write only the paths the user approves, checking their edits the same way. A declined or unanswered Area's cell stays empty, and the drift check treats it as before.
   - **Match the record**: when `progress.md` exists, each approved Area's `paths:` line holds the same patterns as its cell. The pending block in `.drift-ignore` stays as it is, so a pending Area stays exempt as before the upgrade.

Report each Area whose cell is empty (the user can fill it in the table later). Report what was replaced, what was left alone, and the answer on `CODING_STANDARDS.md`. List each pinned entry (area file, Requirement ID, path, sha) and each doc `Source:` left bare with the reason (no commit holds the doc, or a `drafted` Area's file), so the user can pin it by hand.
