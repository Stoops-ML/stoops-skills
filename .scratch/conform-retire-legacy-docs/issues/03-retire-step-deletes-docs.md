# 03: The retire step deletes legacy requirements docs once you approve

Status: ready-for-agent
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

- [ ] The `conform` skill offers the retire step after the last Area's commit and on re-runs, as above, and proposes a list when none is recorded.
- [ ] A decline sets `State: kept`. The `kept` case of `conform-rerun-check.sh` checks that no commit was made and the state is `kept`.
- [ ] On a yes, the delete commit removes exactly the listed docs, applies the link fixes and removes `progress.md`. The `retire` case of `conform-rerun-check.sh` checks:
  - the docs are gone;
  - the fixture ADR and doc no longer link to the deleted path;
  - Legacy ID tokens are still in the ADR;
  - `progress.md` is gone.
- [ ] The open items ticket exists with `Status: needs-triage` when there were open items (checked by the `retire` case).
- [ ] The delete waits for an explicit yes to the shown list. Manual.
- [ ] Trailer rule: with `hook-try.sh`, a delete commit staging a non-exempt doc (such as a `.pdf` at the root) is denied without the trailer and allowed with it, and an all-exempt delete is allowed without it.
- [ ] Trial: in a `--legacy` scratch repo with every Area reviewed, run the retire step. Decline once (the `kept` case passes), then ask again and accept (the `retire` case passes).
