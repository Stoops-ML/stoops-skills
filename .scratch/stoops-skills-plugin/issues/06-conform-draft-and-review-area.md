# 06: `/conform`: draft and review one Area

**What to build:** After the install commit, `/conform` drafts the next Area's Requirements from its code, tests and docs, takes the user through review, and commits the reviewed area file. The code wins over the docs and the tests. Conflicts are shown in the review, not written into Requirements. Each requirement's status after approval reflects the evidence for it. Verification gaps and suspected bugs become `needs-triage` issues.

Spec: `.scratch/spec-driven-workflow/spec.md` (`/conform` skill § New repo flow step 5; Requirements file format; user stories 73–81).

**Blocked by:** 05 (`/conform`: prerequisite and install commit)

**Status:** ready-for-agent

- [ ] It drafts the area file in the spec's format (header, scope, `## Requirements` flat in ID order), with every requirement *proposed* and a real `req-xxx-nnn` ID
- [ ] Source is `conform (derived from code)` or names the doc it drew on
- [ ] It runs the whole-set checks (contradictions, duplicates, unspecified failure behaviour) and the per-requirement checks (one "shall", one behaviour, real rationale) before review
- [ ] Code wins: when code disagrees with docs or tests, the requirement follows the code. Stale docs go onto the cleanup list in `progress.md`. A suspected bug gets a `needs-triage` bug issue in the configured tracker
- [ ] On approval:
  - covered by a test → *implemented*, with the existing test named as it is as the pass criterion
  - not covered → *approved* with `test: TBD` (or an honest `inspection: <criterion>`), and added to the gap list
  - unknown rationale → stays *proposed*, with `Rationale: unknown (derived from code)`
- [ ] Legacy IDs from the confirmed patterns are mapped. One requirement can carry several Legacy IDs, and one Legacy ID can be split across several requirements
- [ ] Existing tests are not renamed
- [ ] One commit adds the area file and removes its paths from the pending block in `.drift-ignore`. `progress.md` marks the Area `reviewed`
- [ ] Verification gaps for the Area are filed as one `needs-triage` issue
- [ ] Scripted trial: in the scratch repo from 05, one Area is drafted and reviewed, including a stale doc, a code/test conflict, a covered and an uncovered requirement, and a Legacy ID. The output is compared against the spec
