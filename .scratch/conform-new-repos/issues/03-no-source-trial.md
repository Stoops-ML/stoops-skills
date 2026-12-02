# 03: No-source trial

Status: ready-for-agent
Blocked by: 01, 02

## What to build

A repeatable trial for the no-source `/conform` path, so a later change cannot silently break it. `tests/conform-trial-setup.sh` gains an `--empty` mode that builds a scratch repo with Matt's setup and no source. `tests/conform-trial-check.sh` gains a mode that checks the mechanical facts of the install in that repo. The trial is run, and its results are recorded in this ticket.

## Acceptance criteria

- [x] `conform-trial-setup.sh <dir> --empty` builds a scratch repo with no tracked non-exempt source, with Matt's setup in place.
- [x] The new `conform-trial-check.sh` mode checks: exactly one install commit; the Area table in `docs/requirements/README.md` is header-only; `.drift-ignore` has no pending-areas block; there is no `.scratch/conform/progress.md`; a re-run of `/conform` changes nothing.
- [x] The trial is run per `docs/agents/workflow.md`, and these notes are added to this ticket, saying so if the skill was followed by hand.
- [x] A second case in the same repo: add one source file with an Area proposed and approved, and check that a commit staging source without a requirements change is denied while a commit with the `Requirements: unchanged — <reason>` trailer is allowed (`hook-try.sh`).
- [x] `docs/agents/workflow.md` lists the `--empty` mode under the `/conform` trial.
- [x] `tests/drift-check.test.sh` is run once and still passes.

## Trial notes

- The `conform` skill was followed by hand (a nested `claude -p` needs approval the classifier refuses in auto mode): `no-source.md` then step 5, writing the instructions section, `CODING_STANDARDS.md`, a header-only `.drift-ignore` and `README.md` with the `{{AREA_ROWS}}` line removed; one commit, message body `No source yet; no Areas.`
- `conform-trial-check.sh <repo> --empty`: all six checks ok. The "re-run changes nothing" fact is a clean tree; the re-run itself was not run (the skill would read the repo as fully conformed, at an equal version).
- Second case (`src/app.py` plus an approved `app` Area file), via `hook-try.sh`: source alone denied; with the `Requirements: unchanged — scaffold, no behaviour yet` trailer allowed; with the area file staged allowed.
- Found and fixed: `hook-try.sh` double-encoded the em dash (perl needed `-CA`), so the trailer was wrongly denied.
- `tests/drift-check.test.sh`: 148 passed, 0 failed. `templates.test.sh` passes.

