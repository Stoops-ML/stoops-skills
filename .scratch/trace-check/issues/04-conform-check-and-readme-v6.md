# 04: `/conform` Check runs the trace check; requirements README goes to v6

**What to build:** In `skills/conform/draft-area.md` § Check, run `bash ${CLAUDE_PLUGIN_ROOT}/lib/trace-check.sh` on the draft and fix what it reports for that Area until it has no findings for it; an Area isn't marked reviewed while it has broken traces. In `templates/requirements-readme.md`, add under the Verification bullet: "The trace check (`lib/trace-check.sh`) fails when a `test:` pass criterion or a Requirement ID cited in a test doesn't resolve." and move the format marker to v6 (and every place the conform skill states the current format version), so `/conform`'s rerun upgrades existing repos. `templates/coding-standards-requirements.md` keeps its rule flagging an `implemented` `test` requirement when no test name contains its Requirement ID.

**Blocked by:** 02

**Status:** resolved

- [x] The `conform` skill's Check runs the trace check and doesn't mark an Area reviewed while it reports findings for that Area (manual: read the text, and `bash tests/templates.test.sh` for the links)
- [x] The requirements README template has the new line under the Verification bullet and the `v6` marker; the conform skill states v6 wherever it names the current version (`bash tests/templates.test.sh`, extended to check the line)
- [x] The review template's Requirement-ID-in-test-name rule is unchanged (`bash tests/templates.test.sh` checks the phrase is still there)
- [x] Trial: `/conform` followed by hand on `conform-trial-setup.sh <dir>`, with one draft Verification naming a mistyped test. The trace check reports it and the reviewed area file has it fixed (`conform-trial-check.sh` for the mechanical facts; the fix is manual)
- [x] Trial: a re-run on `conform-trial-setup.sh <dir> --installed` upgrades the README to v6 (`conform-rerun-check.sh <repo> <before> upgrade`)
- [x] `bash tests/templates.test.sh` passes

## Trial notes

Both trials were followed by hand from this branch's `skills/conform/` files, with `${CLAUDE_PLUGIN_ROOT}` read as this repo's root: the installed plugin is an older copy, and a nested `claude -p` run needs the user's approval. I stood in for the user and approved each proposal.

- **Check trial**, `../stoops-trial-04a` (`conform-trial-setup.sh <dir>`): the install went in at v6 with Areas aut/bil/cfg, `/dist/` and `/vendor/` ignored, Legacy pattern `AUTH-\d+`, and an empty legacy-docs list. The `aut` draft named `tests/test_auth.py "test_login_succeeds_with_valid_pasword"` on req-aut-004. `trace-check.sh` exited 1 with `docs/requirements/authentication.md: req-aut-004: no test "test_login_succeeds_with_valid_pasword" in tests/test_auth.py`. Correcting the name to the test as it is brought it to exit 0. It stayed at 0 after approval, and the Area was then committed as reviewed (5 `proposed`, every rationale unknown; gap and bug issues filed). `conform-trial-check.sh ../stoops-trial-04a aut authentication.md src/auth/login.py src/billing/charge.py` reported all ok, and the committed area file has no `pasword`.
- **Upgrade trial**, `../stoops-trial-04b` (`--installed`, v1, partly conformed): the re-run's Upgrade replaced the README format span (now v6, trace-check line included) and the CLAUDE.md section. `CODING_STANDARDS.md`'s `## Requirements` already matched the template, so nothing was written. There were no doc `Source:` entries to pin (no `--legacy`). `progress.md` was set to v6 and left out of the commit, as rerun.md says. There was no ADR pass because the repo has no `docs/adr/`. `conform-rerun-check.sh ../stoops-trial-04b 3e46e69 upgrade` reported all ok.
- **Full suite** (`tests/all.sh`): every suite passes; `drift-check.test.sh` 196 passed, 0 failed.

## Review notes

`/mattpocock-skills:code-review 1629e4a` (Standards and Spec in parallel). Fixed in the follow-up commit:

- The "reports nothing for the Area" gate held only at Check time; review can drop or renumber requirements afterwards. It moved to Bookkeeping step 1, which runs the trace check again before the Area is marked `reviewed`. The Check's Done-when now asks for each finding to be fixed or listed for review (this also removes the prohibition and the repeated other-Areas caveat).
- A requirement with no test gets `test: TBD` during the Check; it no longer points at the On approval table, which sets statuses before approval.
- A test citing an ID the draft lacks is renumbered or added only when the test checks a real behaviour; otherwise it goes under **Unresolved citations**, and the user decides (a requirement, or a citation fix to the test in its own commit).
- Exit 2 is fixed only when it names a file trace-check can't parse; any other error is reported.
- "the Area's code" in step 3 now reads as the area code (`req-<code>-<nnn>`), not the Area's source.

Kept as is: the exact-sentence README check in `templates.test.sh` (the ticket specifies that line) and the repeated "Exit 2 … run again" tails of Check steps 1 and 3 (each step stands alone).
