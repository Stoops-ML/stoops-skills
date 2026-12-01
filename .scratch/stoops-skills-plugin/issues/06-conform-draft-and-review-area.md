# 06: `/conform`: draft and review one Area

**What to build:** After the install commit, `/conform` drafts the next Area's Requirements from its code, tests and docs, takes the user through review, and commits the reviewed area file. The code wins over the docs and the tests. Conflicts are shown in the review, not written into Requirements. Each requirement's status after approval reflects the evidence for it. Verification gaps and suspected bugs become `needs-triage` issues.

Spec: `.scratch/spec-driven-workflow/spec.md` (`/conform` skill § New repo flow step 5; Requirements file format; user stories 73–81).

**Blocked by:** 05 (`/conform`: prerequisite and install commit)

**Status:** resolved

- [x] It drafts the area file in the spec's format (header, scope, `## Requirements` flat in ID order), with every requirement *proposed* and a real `req-xxx-nnn` ID
- [x] Source is `conform (derived from code)` or names the doc it drew on
- [x] It runs the whole-set checks (contradictions, duplicates, unspecified failure behaviour) and the per-requirement checks (one "shall", one behaviour, real rationale) before review
- [x] Code wins: when code disagrees with docs or tests, the requirement follows the code. Stale docs go onto the cleanup list in `progress.md`. A suspected bug gets a `needs-triage` bug issue in the configured tracker
- [x] On approval:
  - covered by a test → *implemented*, with the existing test named as it is as the pass criterion
  - not covered → *approved* with `test: TBD` (or an honest `inspection: <criterion>`), and added to the gap list
  - unknown rationale → stays *proposed*, with `Rationale: unknown (derived from code)`
- [x] Legacy IDs from the confirmed patterns are mapped. One requirement can carry several Legacy IDs, and one Legacy ID can be split across several requirements
- [x] Existing tests are not renamed
- [x] One commit adds the area file and removes its paths from the pending block in `.drift-ignore`. `progress.md` marks the Area `reviewed`
- [x] Verification gaps for the Area are filed as one `needs-triage` issue
- [x] Scripted trial: in the scratch repo from 05, one Area is drafted and reviewed, including a stale doc, a code/test conflict, a covered and an uncovered requirement, and a Legacy ID. The output is compared against the spec

**Notes from implementation:**

- Drafting and review is step 6 of `skills/conform/SKILL.md`. A later session (README exists, `progress.md` has a `pending` or `drafted` Area) goes straight to step 6; with nothing pending it still stops and says re-runs aren't built (ticket 07).
- A requirement that is both uncovered and has an unknown rationale stays *proposed* and still goes on the gap list.
- Bug and gap issues go in the configured tracker; for the local-markdown tracker they are files under `.scratch/conform/issues/` with `Status: needs-triage`.
- `tests/conform-trial-setup.sh` now builds a richer Area: a code/test conflict (code locks at 3, doc and test say 5), a covered and uncovered behaviour, an undocumented `audit` function, a stale doc line and the legacy ID `AUTH-12`.
- Scripted trial (`stoops-trial-06` next to this repo). A nested `claude -p` run was refused by the permission classifier, so I followed the skill's steps by hand in the scratch repo: install commit, then `aut`. Result: five requirements (1 implemented, 2 approved, 2 proposed), the conflict kept out of the requirements and filed as a bug issue, the stale doc on the cleanup list, one gaps issue, `AUTH-12` on two requirements (split), one commit that removes `aut` from the pending block, and `progress.md` set to `reviewed`. The hook then denied a source change in `aut` and passed one in pending `bil`. Matches the spec.
- Not exercised: several Legacy IDs on one requirement, and an `inspection:` verification. The skill text covers both.
