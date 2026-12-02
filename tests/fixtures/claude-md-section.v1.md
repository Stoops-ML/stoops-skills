<!-- stoops-skills:requirements -->
## Stoops skills: Requirements

Replaced whole by `/conform` on every run; don't edit between the markers.

1. Requirements live in `docs/requirements/`, one file per Area. The format is in `docs/requirements/README.md`.
2. When `/to-spec` writes a Spec: write each new requirement into its area file as *proposed* with the next free ID. Verification keeps its method with `TBD` as the criterion (`test: TBD`). One "shall" per requirement; error or rejection behaviour is its own requirement. Add a `## Requirements changes` section (Add / Change / Retire) after Implementation Decisions, mapping every behaviour-changing story or decision to an entry or to "no Requirements change".
3. When `/to-tickets` writes a ticket, its first acceptance criterion is the requirements-first step, in one of two forms (Requirement IDs may also appear elsewhere in the ticket):
   - `- [ ] Requirements first: req-aut-003 (add: proposed → approved), req-aut-001 (change: new statement per Spec); each set to implemented with its pass criterion filled in, in the commit that lands the code`
   - `- [ ] Requirements first: no change — <reason>`
4. When implementing: requirement, then tests named with its ID, then code. Set *approved* first and *implemented* (pass criterion filled in) in the commit that lands the code; append the source. A retirement lands in the commit that removes the code and deletes the tests carrying its ID. Work with no Spec (a bug fix) writes its requirement straight in as *approved*.
5. A commit that changes non-exempt files without changing observable behaviour ends with the trailer `Requirements: unchanged — <reason>`.
<!-- /stoops-skills:requirements -->
