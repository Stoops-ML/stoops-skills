<!-- stoops-skills:requirements -->
## Stoops skills: Requirements

Replaced whole by `/conform` on every run; don't edit between the markers.

1. Requirements live in `docs/requirements/`, one file per Area. The format is in `docs/requirements/README.md`.
2. When `/to-spec` writes a Spec: write each new requirement into its area file as *proposed* with the next free ID. Verification keeps its method with `TBD` as the criterion (`test: TBD`). One "shall" per requirement; error or rejection behaviour is its own requirement. Add a `## Requirements changes` section (Add / Change / Retire) after Implementation Decisions, mapping every behaviour-changing story or decision to an entry or to "no Requirements change". Copy the Spec's user stories, exactly as written, into `docs/stories/<slug>.md` (the Spec directory's name), opening with a `Spec: <path>` line; never edit that file afterwards, and give it no IDs or status.
3. When `/to-tickets` writes a ticket, its first acceptance criterion is the requirements-first step, in one of two forms (Requirement IDs may also appear elsewhere in the ticket):
   - `- [ ] Requirements first: req-aut-003 (add: proposed → approved), req-aut-001 (change: new statement per Spec); each set to implemented with its pass criterion filled in, in the commit that lands the code`
   - `- [ ] Requirements first: no change — <reason>`
4. When implementing: requirement, then tests named with its ID, then code. Set *approved* first and *implemented* (pass criterion filled in) in the commit that lands the code; append the source: the stories file for work from a Spec, the ticket otherwise. A retirement lands in the commit that removes the code and deletes the tests carrying its ID. Work with no Spec (a bug fix) writes its requirement straight in as *approved*.
5. A commit that changes non-exempt files without changing observable behaviour ends with the trailer `Requirements: unchanged — <reason>`.
6. When a new requirement fits no existing Area, `/to-spec` (and `/implement` for work with no Spec) proposes an Area (three-letter code, name, one-line scope) in the same message as the requirements, and creates it only after the user approves. Creating it means adding a row to the Area table in `docs/requirements/README.md` and creating the area file, in the same commit as the first requirement written into it.
7. When a ticket's work is committed (and reviewed, if you review), set its `Status: resolved` in a follow-up commit. `/whats-next` treats any other status except `wontfix` as open, so a finished ticket left at `ready-for-agent` gets recommended again. When the input was a Spec with no tickets, set `Status: resolved` on the spec file itself and tick nothing. This is for the local-markdown tracker; with any other tracker, close the issue as `docs/agents/issue-tracker.md` describes.
<!-- /stoops-skills:requirements -->
