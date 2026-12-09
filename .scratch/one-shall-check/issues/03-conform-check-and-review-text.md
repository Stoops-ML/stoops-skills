# 03: `/conform` Check runs the script; review template drops the agent's count

**What to build:** In `skills/conform/draft-area.md` § Check, replace the agent's "one shall" check with running `bash ${CLAUDE_PLUGIN_ROOT}/lib/req-check.sh docs/requirements/<file>.md` on the draft and splitting what it reports, until it exits 0. The agent keeps judging "one behaviour". In `templates/coding-standards-requirements.md` step 5, keep "more than one behaviour in one statement" and "no shall", and drop the agent's "shall" count (the drift check covers every commit Claude makes; see the spec for why the template can't call the script). README and `claude-md-section.md` rules are unchanged, so the format stays v5.

**Blocked by:** 01

**Status:** ready-for-agent

- [ ] The `conform` skill's Check runs the script and ends on its exit status 0 (manual: read the text, and `bash tests/templates.test.sh` for the links)
- [ ] The rule "one shall" is stated once in the `conform` skill's files: the Draft bullet points at the Check (manual, under `CODING_STANDARDS.md` § Skill files rule 1)
- [ ] Trial: `/conform` followed by hand on `conform-trial-setup.sh <dir>`, with one source behaviour written up as a two-"shall" draft requirement. The script reports it and the reviewed area file has it split (`conform-trial-check.sh` for the mechanical facts; the split is manual)
- [ ] `bash tests/templates.test.sh` passes
- [ ] Plugin version bumped (minor), in its own commit
