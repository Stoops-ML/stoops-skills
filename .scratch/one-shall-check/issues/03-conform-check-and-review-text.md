# 03: `/conform` Check runs the script; review template drops the agent's count

**What to build:** In `skills/conform/draft-area.md` § Check, replace the agent's "one shall" check with running `bash ${CLAUDE_PLUGIN_ROOT}/lib/req-check.sh docs/requirements/<file>.md` on the draft and splitting what it reports, until it exits 0. The agent keeps judging "one behaviour". In `templates/coding-standards-requirements.md` step 5, keep "more than one behaviour in one statement" and "no shall", and drop the agent's "shall" count (the drift check covers every commit Claude makes; see the spec for why the template can't call the script). README and `claude-md-section.md` rules are unchanged, so the format stays v5.

**Blocked by:** 01

**Status:** resolved

- [x] The `conform` skill's Check runs the script and ends on its exit status 0 (manual: read the text, and `bash tests/templates.test.sh` for the links)
- [x] The rule "one shall" is stated once in the `conform` skill's files: the Draft bullet points at the Check (manual, under `CODING_STANDARDS.md` § Skill files rule 1)
- [x] Trial: `/conform` followed by hand on `conform-trial-setup.sh <dir>`, with one source behaviour written up as a two-"shall" draft requirement. The script reports it and the reviewed area file has it split (`conform-trial-check.sh` for the mechanical facts; the split is manual)
- [x] `bash tests/templates.test.sh` passes
- [x] Plugin version bumped (minor), in its own commit

## Trial notes

- The template's step 5 had no "shall" count to drop: it flags `no "shall"` and "more than one behaviour in one statement", the two the ticket keeps. It is unchanged; `templates.test.sh` now checks both phrases are still there.
- `/conform` followed by hand from the repo root in `../stoops-trial-03` (built with `conform-trial-setup.sh`), since the changed skill isn't in the installed plugin and a nested `claude -p` needs approval. The user's answers were taken as the obvious ones (Areas aut, bil, cfg; `/dist/`, `/vendor/` ignored; patterns `AUTH-\d+`, `REQ-\d+`; no legacy requirements docs).
- The aut draft wrote the failed-password path as one requirement, "login shall record a sign-in failure for that user and shall return False". `req-check.sh` printed `docs/requirements/authentication.md: req-aut-002: 2 "shall"s` and exited 1; after splitting it into req-aut-002 (record) and req-aut-005 (return False) it exited 0. The reviewed area file has the split (manual); `conform-trial-check.sh ../stoops-trial-03 aut authentication.md src/auth/login.py src/billing/charge.py` passes.
- Full suite (`tests/all.sh`) passed at 1caa67f: `drift-check.test.sh` 180 passed, 0 failed; every other suite passed.
- Review (`/mattpocock-skills:code-review cf2f838`, Standards and Spec in parallel): both flagged that the Check's per-requirement list had dropped "no shall", which `req-check.sh` doesn't report; restored as "a Statement with a "shall"". Also took the glossary terms Statement and Requirement ID, and moved "run the script again" from Done-when into step 1. Declined: the command string repeated in `templates.test.sh` (the test pins the link), and the failure-path wording shared by Draft and Check (older text, outside this ticket). `templates.test.sh` passes after the fixes.
