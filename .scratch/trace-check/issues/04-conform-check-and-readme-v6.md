# 04: `/conform` Check runs the trace check; requirements README goes to v6

**What to build:** In `skills/conform/draft-area.md` § Check, run `bash ${CLAUDE_PLUGIN_ROOT}/lib/trace-check.sh` on the draft and fix what it reports for that Area until it has no findings for it; an Area isn't marked reviewed while it has broken traces. In `templates/requirements-readme.md`, add under the Verification bullet: "The trace check (`lib/trace-check.sh`) fails when a `test:` pass criterion or a Requirement ID cited in a test doesn't resolve." and move the format marker to v6 (and every place the conform skill states the current format version), so `/conform`'s rerun upgrades existing repos. `templates/coding-standards-requirements.md` keeps its rule flagging an `implemented` `test` requirement when no test name contains its Requirement ID.

**Blocked by:** 02

**Status:** ready-for-agent

- [ ] The `conform` skill's Check runs the trace check and doesn't mark an Area reviewed while it reports findings for that Area (manual: read the text, and `bash tests/templates.test.sh` for the links)
- [ ] The requirements README template has the new line under the Verification bullet and the `v6` marker; the conform skill states v6 wherever it names the current version (`bash tests/templates.test.sh`, extended to check the line)
- [ ] The review template's Requirement-ID-in-test-name rule is unchanged (`bash tests/templates.test.sh` checks the phrase is still there)
- [ ] Trial: `/conform` followed by hand on `conform-trial-setup.sh <dir>`, with one draft Verification naming a mistyped test. The trace check reports it and the reviewed area file has it fixed (`conform-trial-check.sh` for the mechanical facts; the fix is manual)
- [ ] Trial: a re-run on `conform-trial-setup.sh <dir> --installed` upgrades the README to v6 (`conform-rerun-check.sh <repo> <before> upgrade`)
- [ ] `bash tests/templates.test.sh` passes
