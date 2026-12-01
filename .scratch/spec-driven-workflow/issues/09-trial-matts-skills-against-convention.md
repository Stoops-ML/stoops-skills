# 09: Trial Matt's spec and ticket skills against the convention

Type: task
Status: claimed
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
