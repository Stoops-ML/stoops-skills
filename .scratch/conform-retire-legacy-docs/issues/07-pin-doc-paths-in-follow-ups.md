# 07: The follow-ups ticket pins paths to the docs it deletes

Status: resolved
Blocked by: 06

## What to build

Step 5 of the retire step (`retire.md`, "Follow-ups ticket") copies the items under `## Open items` into the ticket "each as it stood". An item can name a legacy requirements doc that step 7 is about to delete, typically a stale-docs entry from drafting an Area, such as `docs/specs/authentication.md (lockout at 5; …)`. Step 4's link scan has already run by then, and it reads tracked files, not the ticket that step 5 is about to write, so the ticket keeps a bare path that dangles once the doc is gone. Found in ticket 06's trial (`../stoops-trial-legacy-06`, `.scratch/conform/issues/05-conform-follow-ups.md`).

When step 5 moves an item, it writes each path naming a listed doc as `` `<path> @ <sha>` ``, the form step 4 uses for a pinned path. `<sha>` is `git rev-parse HEAD`, the last commit that still holds the doc. Legacy ID tokens and the rest of the item stay as written. Paths to files that aren't being deleted are left alone.

## Acceptance criteria

- [x] The `conform` skill's retire step pins each listed doc path in the open items it moves into the follow-ups ticket, with the same `<sha>` rule as step 4's pinned path, and changes nothing else in the item.
- [x] `conform-trial-setup.sh --reviewed --legacy` adds an open item naming `docs/specs/authentication.md`, so the retire trial exercises the pin.
- [x] The `retire` case of `conform-rerun-check.sh` checks:
  - each moved item's text is in the ticket, with any listed doc path compared in its pinned form (today it matches each item verbatim, which a pinned item would fail);
  - no bare path to a listed doc is left in the ticket (every mention is followed by ` @ <sha>`);
  - `git show <sha>:<path>` succeeds for each pin.
- [x] Trial: in a `--reviewed --legacy` scratch repo, run the retire step. The `retire` case of `conform-rerun-check.sh` passes. Record in the trial notes whether the trial was followed by hand.
- [x] `bash tests/all.sh` passes.

## Notes

- `retire.md` step 5: an open item moved into the follow-ups ticket has every path naming a listed doc written as `` `<path> @ <sha>` `` (`<sha>` = `git rev-parse HEAD`, as step 4's pinned path); a path already in backticks keeps one pair; nothing else in the item changes.
- `conform-trial-setup.sh --reviewed --legacy` adds a third open item, `Stale docs: docs/specs/authentication.md (lockout at 5; the code locks at 3)`. `docs/agents/workflow.md` says so.
- `conform-rerun-check.sh retire`: items compare against the ticket with each listed doc path unpinned on both sides (backticks and ` @ <sha>` dropped), so a pinned copy matches; then no listed doc path may be left in the ticket once its pinned mentions are removed; each pin must be readable with `git show <sha>:<path>`, and an item naming a listed doc with no pin in the ticket fails.

### Trial

Followed `skills/conform/retire.md` by hand from this repo (the installed plugin is older than the branch, and a nested `claude -p` is refused in auto mode); Claude also played the user's side of each answer and approval.

- Repo `../stoops-trial-legacy-07`, built with `conform-trial-setup.sh <dir> --reviewed --legacy`; `<before>` = `0834ed9`.
- Coverage pass: AUTH-12 and AUTH-13 covered by Legacy ID; AUTH-14 answered `requirement (aut)` → req-aut-003, `proposed`, pinned `Source:` (`64b503c`).
- Follow-ups ticket `.scratch/conform/issues/02-conform-follow-ups.md` (`4a07c8c`): the stale-docs item reads `` `docs/specs/authentication.md @ 64b503c…` (lockout at 5; the code locks at 3) ``; the other two items verbatim.
- Delete commit `3a2d697`: the doc and `progress.md` removed, `docs/notes.md`'s link pointed at the aut area file, no trailer.
- `conform-rerun-check.sh ../stoops-trial-legacy-07 0834ed9 retire`: all ok, exit 0.
- Regression: on `../stoops-trial-legacy-06` (ticket 06's trial, whose ticket kept the bare path) the check now fails with "bare path to docs/specs/authentication.md in the ticket" and "no pinned path", as it should; its other checks still pass.

Full suite (`bash tests/all.sh`) passes; `drift-check.test.sh` 168 passed, 0 failed.

### Review

`/code-review f5c23c9` (Standards and Spec sub-agents in parallel). Fixed in the follow-up commit:

- `retire.md` step 5 repeated step 4's `git rev-parse HEAD`; it now only points at step 4 (one place per rule).
- The check didn't test "the same `<sha>` rule as step 4": any commit holding the doc passed. Each pin must now be the parent of the commit that added the ticket (HEAD when step 5 wrote it).
- A longer path holding a listed one (`legacy/docs/specs/authentication.md`) counted as a bare mention; the path is now matched only between non-path characters.
- The escape missed ERE characters `( ) { } + ? |`, and `unpin` put `$doc` unescaped into a sed replacement; both fixed, with the escape, boundaries and pin pattern each defined once.
- Found while testing the fixes: `unpin` left a closing backtick when the pin ended the line, because the boundary after the path could take it; that boundary now excludes a backtick. Edge cases tried by hand (pinned in and out of backticks, a path in a longer path, a sentence-ending period, a bare path in backticks, a path with `(`, `)` and `+`) all give the expected result; trial 07 still passes, trial 06 still fails on its bare path.

Left as is: a relative path or bare file name naming a listed doc in an open item isn't caught (stale-docs items name repo paths, and step 5 says "every path naming a listed doc"); comparing items with backticks around the path dropped hides a change to those backticks only; unquoted `$docs`/`$tickets` match the rest of the script, and no rule covers path spaces in `tests/`.
