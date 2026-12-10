# 03: The retire step deletes legacy requirements docs once you approve

Status: resolved
Blocked by: 01

## What to build

The `conform` skill gets a retire step, its own step next to the ADR pass.

**When it's offered:**

- straight after the commit of the last pending Area;
- on any re-run where every Area is reviewed and `## Legacy requirements docs` is `pending` or `drafted`.

When the state is `kept`, it runs only if the user asks. When `progress.md` records no list (a repo conformed before v5), it proposes one using the install's rules plus the doc paths named in `Source:`, and the user confirms it.

**When the user declines:** set `State: kept` and keep `progress.md`. A re-run whose only unfinished item is `kept` counts as fully conformed and stays quiet.

**When the user accepts:**

1. Search tracked files for links to the docs being deleted, and propose a fix for each: point it at `<path> @ <sha>` or at the requirement that replaced it. Leave Legacy ID tokens alone.
2. Move the remaining `## Open items` into one `needs-triage` ticket in the repo's tracker. Skip it when there are none.
3. Show the final list of files to delete and wait for an explicit yes. Nothing skips this.
4. Make one commit, `Retire legacy requirements docs`, whose body lists the files. It deletes the docs, applies the link fixes and removes `progress.md`; when git ignores `progress.md`, delete it and say so. Add `Requirements: unchanged — legacy requirements docs retired` only when a staged file isn't exempt from the drift check.

Stale docs that are not legacy requirements docs are never deleted. They only travel in the ticket. The coverage pass for uncovered sections is ticket 04; this ticket deletes without it.

## Acceptance criteria

- [x] The `conform` skill offers the retire step after the last Area's commit and on re-runs, as above, and proposes a list when none is recorded (that branch manual: no fixture builds it).
- [x] A decline sets `State: kept`. The `kept` case of `conform-rerun-check.sh` checks that no commit was made and the state is `kept`.
- [x] On a yes, the delete commit removes exactly the listed docs, applies the link fixes and removes `progress.md`. The `retire` case of `conform-rerun-check.sh` checks:
  - the docs are gone;
  - the fixture ADR and doc no longer link to the deleted path;
  - Legacy ID tokens are still in the ADR;
  - `progress.md` is gone.
- [x] The open items ticket exists with `Status: needs-triage` when there were open items (checked by the `retire` case).
- [x] The delete waits for an explicit yes to the shown list. Manual.
- [x] Trailer rule: with `hook-try.sh`, a delete commit staging a non-exempt doc (such as a `.pdf` at the root) is denied without the trailer and allowed with it, and an all-exempt delete is allowed without it.
- [x] Trial: in a `--legacy` scratch repo with every Area reviewed, run the retire step. Decline once (the `kept` case passes), then ask again and accept (the `retire` case passes).

## Trial notes

Followed by hand from the repo root: the `conform` skill changed on this branch, so the installed plugin is older, and a nested `claude -p` run is refused in auto mode. Trial repo: `../stoops-trial-legacy-03`, built with `conform-trial-setup.sh ../stoops-trial-legacy-03 --reviewed --legacy`.

- `--reviewed` is new in `conform-trial-setup.sh`: every Area reviewed at the plugin's current format (v5), `progress.md` committed with `## Legacy requirements docs` `State: pending` and two open items, aut's `Source:` pinned to the fixture doc. The fixture ADR (and the `--adrs` one) now carries `AUTH-12`, so "Legacy ID tokens are still in the ADR" has something to check.
- Before the run (red): the `kept` case failed on the state, the `retire` case on the missing delete commit.
- Re-run (step 7): fully conformed, equal v5, ADR pass found nothing, step 9 offered. Declined: `State: kept`, no commit. `conform-rerun-check.sh <repo> fc44634 kept`: 4/4 ok.
- Asked again and accepted (`retire.md`). Links: the ADR and `docs/notes.md` (the README row and the pinned `Source:` share the file name but resolve elsewhere). Fixes: the ADR now points at req-aut-001 in the area file, `docs/notes.md` at the area file plus `` `docs/specs/authentication.md @ fc44634…` ``. Follow-ups ticket `02-conform-follow-ups.md` (`needs-triage`, both open items) committed on its own, then the delete commit after the yes. `hook-try.sh` said allow with no trailer (all exempt). `conform-rerun-check.sh <repo> fc44634 retire`: 18/18 ok.
- Found by the trial: `git rm` refuses `progress.md` because its uncommitted changes (here `State: kept`, the `moved to` line) are expected; `retire.md` now says `git rm -f`.
- Trailer rule: `tests/hook-try.test.sh` stages a root `spec.pdf` delete (denied without the trailer, allowed with it) and a `docs/specs/` delete alone (allowed without).
- The "no recorded list" branch (proposal at retire time) is prose only: no fixture builds a v5 repo with every Area reviewed and no list. Manual.
- `--reviewed`, `--reviewed --adrs --legacy`, `--installed --legacy` and `--legacy` all build.
- Full suite (`tests/all.sh`): every suite passes; `drift-check.test.sh` 168 passed, 0 failed.

### After review

The review (Standards and Spec sub-agents, base `1540461`) found, and the follow-up commit fixes:

- **Resumability of the follow-ups ticket**: the `moved to` line was written after the ticket commit, so a session lost in between would file it twice. Now the ticket is written, then `progress.md` gets the `moved to` line, then the ticket is committed; a resumed session commits a named but uncommitted ticket.
- **One place per rule**: `retire.md`'s Decline no longer restates step 9's offer rule; its commit step points at step 5 of `SKILL.md` for staging; its doc filter points at the Upgrade rule in `rerun.md`; `rerun.md` item 6 is a bare pointer.
- **Resume guard named the wrong step** (fixes only appear in step 5); it now asks for step 4's yes again. A non-yes at step 4 now ends the step with the state as it is.
- **"retired" beside a pinned link** clashed with the glossary's retired requirement; it now says the doc was deleted. A bare `Source:` pin is stated to count as a link fix, so the delete commit still holds only deletions, link fixes and `progress.md` (ticket 04).
- `workflow.md` lists the new check cases; the check gets a `section_of` helper, the `kept` case first asserts the section lists docs, and the trailer check's stand-in for `DEFAULT_EXEMPT` is labelled as one.

Left as is: `State: drafted` in step 9's offer rule, which ticket 04 writes. For ticket 04: its coverage pass has to run before step 3, so the follow-ups ticket can list the new requirements.

Re-checked on `../stoops-trial-legacy-03`: `retire` 18/18 ok; a fresh `--reviewed --legacy` repo with `State: kept`: `kept` 5/5 ok.
