# 07: The follow-ups ticket pins paths to the docs it deletes

Status: ready-for-agent
Blocked by: 06

## What to build

Step 5 of the retire step (`retire.md`, "Follow-ups ticket") copies the items under `## Open items` into the ticket "each as it stood". An item can name a legacy requirements doc that step 7 is about to delete, typically a stale-docs entry from drafting an Area, such as `docs/specs/authentication.md (lockout at 5; …)`. Step 4's link scan has already run by then, and it reads tracked files, not the ticket that step 5 is about to write, so the ticket keeps a bare path that dangles once the doc is gone. Found in ticket 06's trial (`../stoops-trial-legacy-06`, `.scratch/conform/issues/05-conform-follow-ups.md`).

When step 5 moves an item, it writes each path naming a listed doc as `` `<path> @ <sha>` ``, the form step 4 uses for a pinned path. `<sha>` is `git rev-parse HEAD`, the last commit that still holds the doc. Legacy ID tokens and the rest of the item stay as written. Paths to files that aren't being deleted are left alone.

## Acceptance criteria

- [ ] The `conform` skill's retire step pins each listed doc path in the open items it moves into the follow-ups ticket, with the same `<sha>` rule as step 4's pinned path, and changes nothing else in the item.
- [ ] `conform-trial-setup.sh --reviewed --legacy` adds an open item naming `docs/specs/authentication.md`, so the retire trial exercises the pin.
- [ ] The `retire` case of `conform-rerun-check.sh` checks:
  - each moved item's text is in the ticket, with any listed doc path compared in its pinned form (today it matches each item verbatim, which a pinned item would fail);
  - no bare path to a listed doc is left in the ticket (every mention is followed by ` @ <sha>`);
  - `git show <sha>:<path>` succeeds for each pin.
- [ ] Trial: in a `--reviewed --legacy` scratch repo, run the retire step. The `retire` case of `conform-rerun-check.sh` passes. Record in the trial notes whether the trial was followed by hand.
- [ ] `bash tests/all.sh` passes.
