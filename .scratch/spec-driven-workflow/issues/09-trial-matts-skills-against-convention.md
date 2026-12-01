# 09: Trial Matt's spec and ticket skills against the convention

Type: task
Status: resolved
Blocked by: 04

## Question

Do `/to-spec` and `/to-tickets` follow the requirements-first convention from "How a ticket carries the requirements-first step" (04) when it is given only through `CLAUDE.md`, or does either need a thin stoops-skills wrapper?

HITL: both skills can only be started by the user. Checklist:

1. In a scratch repo (or a throwaway branch), add the draft `## Stoops skills: Requirements` section to `CLAUDE.md` and a minimal `docs/requirements/` (README with one area, one area file with two requirements).
2. Talk through a small feature that adds one requirement and changes another, then run `/to-spec`.
3. Check: does the Spec have `## Requirements changes` (Add / Change / Retire)? Was the new requirement written into the area file as *proposed*, with an ID taken from the registry?
4. Run `/to-tickets` on that Spec.
5. Check: is the first acceptance criterion of every ticket in the requirements-first form (IDs listed, or `no change — <reason>`)?
6. Record pass/fail per skill. If a skill fails, note what it did instead (that tells us what the wrapper must add).

## Comments

- 2026-12-01: Step 1 done. Scratch repo at `C:\Users\tavai\Documents\stoops-trial` (own git repo, commit `8258497`): Matt's `docs/agents/` copied from stoops-skills, the draft `## Stoops skills: Requirements` section in `CLAUDE.md`, `docs/requirements/README.md` (area `tsk`) and `tasks.md` with `req-tsk-001` (add) and `req-tsk-002` (list in added order), a tiny Python CLI and two passing tests named with the IDs. Trial feature: due dates (adds a requirement, changes `req-tsk-002`). Steps 2–6 run in a fresh session in that repo.
- 2026-12-01: Finding during step 2. At the end of grilling, the grilling session offered to write the Spec and tickets itself (proposing a two-ticket split, IDs `req-tsk-003`/`004`, `ready-for-agent`), instead of leaving that to `/to-spec` and `/to-tickets`. It had read `CLAUDE.md` rule 2 ("Write each new requirement into its area file as *proposed*"), which doesn't say which skill does the writing. Likely fix: scope rules 2 and 3 to the skill ("When `/to-spec` writes a Spec…", "When `/to-tickets` writes a ticket…"). The offer is declined so the trial still tests `/to-spec` and `/to-tickets`.

## Answer

Trial run (2026-12-01) in `C:\Users\tavai\Documents\stoops-trial`. Feature: due dates for the task CLI. Outputs: `.scratch/due-dates/spec.md` and `issues/01-add-due.md`, `issues/02-list-by-due.md` in that repo, plus `req-tsk-003` and `req-tsk-004` written into `docs/requirements/tasks.md`.

**`/to-spec`: pass.** It wrote `## Requirements changes` after Implementation Decisions, with Add / Change / Retire lists, each entry mapped to user stories, and an "Unchanged" line for `req-tsk-001`. It wrote the two new requirements into the area file as *proposed*, with the next IDs in order and `Source:` set to the Spec. The `req-tsk-002` change stayed in the Spec only. Misses:
- `Verification: TBD` with no method (the format asks for `test: TBD`).
- `req-tsk-003` is a compound statement: the success path and the rejection path are two "shall"s in one requirement.

**`/to-tickets`: pass.** Both tickets open with the requirements-first criterion in the exact form, with IDs on the right ticket (01: add `req-tsk-003`; 02: change `req-tsk-002`, add `req-tsk-004`), blocking set (02 blocked by 01), and no IDs in "What to build". Minor: ticket 02 names `req-tsk-002` in a later criterion about moving its test.

**Grilling (finding):** the grilling session offered to write the Spec and tickets itself, because `CLAUDE.md` rule 2 doesn't say which skill writes.

**Verdict: no wrapper skills.** `CLAUDE.md` plus the README reach both skills. Three amendments to the `## Stoops skills: Requirements` section from "How a ticket carries the requirements-first step" (04):

1. Rules 2 and 3 name their skill: "When `/to-spec` writes a Spec…", "When `/to-tickets` writes a ticket…", so a grilling session leaves the writing to them.
2. Rule 2 adds: Verification keeps its method, with `TBD` only as the criterion (`test: TBD`); one "shall" per requirement, with error or rejection behaviour as its own requirement.
3. Rule 3 drops "Requirement IDs appear only in this criterion": naming a test or requirement by ID elsewhere in a ticket is harmless and useful.
