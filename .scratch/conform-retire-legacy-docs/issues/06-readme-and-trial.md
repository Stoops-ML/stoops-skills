# 06: README and an end-to-end trial

Status: resolved
Blocked by: 02, 03, 04, 05

## What to build

The README describes the feature, and one trial runs it from start to finish:

- **"Conforming an existing repo"** gains a step for retiring legacy requirements docs. It says when the step is offered, that it waits for an explicit yes, and that it can be declined.
- **"Along the way"** notes that `Source:` entries drawn from a doc are pinned to a commit.
- **The README's line that `Source:` "never points at a file that isn't kept"** is updated to cover pinned doc paths.
- **A full trial** in a fresh `--legacy` scratch repo runs: install, every Area drafted and reviewed, the retire step with the coverage pass, then `/whats-next` before and after the retire.
- **Then** the plugin version is bumped to 0.4.0 in its own commit.

## Acceptance criteria

- [x] The README has the new step, the pinned `Source:` note and the corrected `Source:` line. `bash tests/templates.test.sh` passes; the wording is checked manually.
- [x] Full trial:
  - `conform-trial-check.sh --legacy` passes after the install;
  - `conform-rerun-check.sh <repo> <before> retire` passes after the retire step;
  - `/whats-next` recommends `/conform` between the last Area and the retire, and doesn't after (manual).
- [x] `bash tests/all.sh` passes.
- [x] The plugin version is 0.4.0, in a commit touching only `plugin.json`.

## Notes

- README: "Conforming an existing repo" step 2 now names legacy requirements docs among what the install proposes, and a new step 5 covers the retire step (when it is offered, the coverage pass, the follow-ups ticket, the explicit yes, the decline). "Along the way" gains "Doc sources are pinned to a commit". The `Source:` line in "Where user stories are kept" names the deleted legacy requirements doc as the one exception, readable through `git show <sha>:<path>`.
- README's `/whats-next` section was stale after ticket 05: it said 20 rules and had no row for the retire step. It now says 21 and has the row. `templates.test.sh` counted rows with a regex that stopped at 20, so it still passed on 21 rows; it now counts to 29, wants 21, and checks that the README's rule count matches the table.

### Trial

Repo `../stoops-trial-legacy-06`, built with `conform-trial-setup.sh <dir> --adrs --legacy`. `/conform` and `/whats-next` were followed by hand from their `SKILL.md` files in this repo (a nested `claude -p` is refused in auto mode, and the installed plugin is older than the branch); Claude also played the user's side of each approval.

- Install (`8099873`): Areas aut, bil, cfg; `/vendor/` and `/dist/` in `.drift-ignore`; patterns `AUTH-\d+`, `BILL-\d+`, `REQ-\d+`. The legacy-doc proposal listed `docs/specs/authentication.md` and `docs/notes.md` (it holds AUTH-12 and REQ-77); the user dropped `docs/notes.md`, exercising the edit. `conform-trial-check.sh <repo> --legacy`: 4 ok, 0 failed.
- ADR pass (`7d6c345`): `retry-policy.md` → `0004-retry-policy.md` (link in `docs/notes.md`), `# Logging` added, duplicate 0003 to Open items.
- Areas, one commit each (`6f751b2`, `bda1438`, `78f8d75`): req-aut-001 and req-aut-004 carry `Source: docs/specs/authentication.md @ <sha>`; AUTH-14 unmapped; bug and gap issues 01–04 filed.
- `/whats-next` between the last Area and the retire: `conform_partial=no`, `conform_retire=pending` → row 6, `/conform`. Mid-step (`drafted`) also row 6.
- Retire (`<before>` = `78f8d75`): coverage pass found AUTH-14 uncovered (AUTH-12, AUTH-13 covered by Legacy ID), answered `requirement (aut)` → req-aut-005, `proposed`, pinned `Source:` (`72deb74`); follow-ups ticket `05-conform-follow-ups.md` (`93bf0e3`); link fixes in ADR 0001 and `docs/notes.md` (to the area file) and in bug issue 01 (to the pinned path); delete commit `c2b3b79`, no trailer. `conform-rerun-check.sh <repo> 78f8d75 retire`: all ok after the two check fixes below.
- `/whats-next` after: `conform_retire=none`; rows 1–17 don't match, row 18 (`needs_triage`) → `/triage`, not `/conform`.

The trial found two bugs in `conform-rerun-check.sh`'s `retire` case, both fixed:

- The follow-ups ticket copies `progress.md`'s open items, so git's rename detection paired it with the deleted `progress.md` (55% similar) and `--diff-filter=A` missed it ("want one needs-triage ticket added, got ''"). The ticket lookup now uses `--no-renames`.
- The removed-line filter `^-[^-]`, meant to skip the `--- a/<path>` header, also skipped a removed Markdown list item (`-- Docs and tests: …`), so the pinned-path fix in bug issue 01 failed "no line naming a listed doc removed". It now drops only the header.

Regression: the fixed check still passes on `stoops-trial-legacy-04a`, `-04b`, `-04c`. On `-03` its one failure is the coverage assertion from ticket 04, which that repo predates; the two fixed lines don't touch it.

Observation, not fixed (the retire step is ticket 03/04's, out of this ticket's scope): the follow-ups ticket copies Open items as they stood, so a stale-docs item naming a doc being deleted (`docs/specs/authentication.md`) lands in the ticket as a bare path after step 4's link scan has run. The doc is still readable through the pinned `Source:` lines, but the ticket's own mention dangles. A fix would pin listed doc paths when step 5 moves the items.

Full suite (`bash tests/all.sh`) passes; `drift-check.test.sh` 168 passed, 0 failed.

### Review

`/code-review 73dc95b` (Standards and Spec sub-agents in parallel). Fixed in the follow-up commit:

- README step 5 said the step is offered "until you answer"; it is offered until the user finishes or declines it (an unfinished accept stays `pending` or `drafted`). It also said a ticket is always filed; it is filed only when there are follow-ups.
- README `/whats-next` row read as true for a repo with no recorded list (`conform_retire=none`, where row 6 doesn't fire); it now says the retire step is offered or under way.
- The `Source:` paragraph stacked "never … the one exception … only"; reworded as one clause.
- `templates.test.sh` row regex capped at 29, the same silent ceiling that hid row 21; it now matches any row number.

Left as is: "retire" for docs alongside the `retired` Requirement status (the glossary and Spec use it for docs too); the removed-line filter dropping a content line starting `-- a/` (no such line in Markdown fixtures); the README table's row order, which lists common answers, not the table order; the literal 21 in the test, now cross-checked against the README.
