# 09: Trial Matt's spec and ticket skills against the convention

Type: task
Status: open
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
