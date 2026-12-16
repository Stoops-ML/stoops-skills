# 01: Citation rule in the CLAUDE.md section; requirements README goes to v7

**What to build:** In `templates/claude-md-section.md` item 4, add the Citation rule from the spec's Implementation Decisions (Rule and Lifecycle): code written or changed for a requirement carries the bare Requirement ID in a comment on the function or block that satisfies it; a retirement commit removes the Citations with the code and tests; a changed statement means grepping the ID and updating each cited block; a commit with the `Requirements: unchanged` trailer needs none; no backfill. Mention **Citation** where the README template describes how requirements relate to tests and code, if it does. Move the format marker in `templates/requirements-readme.md` to v7 (and every place the conform skill states the current format version), freeze the v6 copy in `tests/fixtures/` as the others were, so `/conform`'s rerun upgrades existing repos. The **Citation** glossary entry is already in `GLOSSARY.md`: commit it before this ticket is worked.

**Blocked by:** none

**Status:** ready-for-agent

- [x] Requirements first: no change — this repo has no `docs/requirements/` area files; the rule is a template text change
- [x] The CLAUDE.md section template's item 4 states the Citation rule: bare ID, language's comment syntax, on the function or block, retirement removes it, changed statement updates it, `unchanged` trailer exempts, no backfill (`bash tests/templates.test.sh`, extended to check the phrases; the wording is manual)
- [x] `GLOSSARY.md` defines **Citation**, and the template and conform skill use no other word for it ("tag", "annotation", "code trace"): grep each across `templates/` and `skills/`
- [x] The requirements README template carries the `v7` marker; the conform skill states v7 wherever it names the current version; `tests/fixtures/` holds a frozen v6 copy of the README and the CLAUDE.md section (`bash tests/templates.test.sh`)
- [x] Trial: a re-run on `conform-trial-setup.sh <dir> --installed` upgrades the README and CLAUDE.md section to v7 (`conform-rerun-check.sh <repo> <before> upgrade`)
- [x] `bash tests/templates.test.sh` passes
- [ ] Plugin version bumped to 0.7.0 in its own commit, touching only `plugin.json`, after the work is reviewed

## Trial notes

- Followed `skills/conform/rerun.md` ("Upgrade", items 1 and 2) by hand in `../stoops-trial-citations` (built with `conform-trial-setup.sh --installed`); a nested `claude -p` run was not attempted. `conform-rerun-check.sh <repo> <before> upgrade` passed (format marker v1 to v7, area table and Conventions untouched).
- The only frozen fixture before this ticket was v1 (the trial setup installs from it), so the v6 copies are new: `tests/fixtures/requirements-readme.v6.md` and `claude-md-section.v6.md`. The setup still installs from v1.
- Grep for another word for Citation ("tag", "annotation", "code trace") is now a check in `tests/templates.test.sh`, limited to `*.md` under `templates/` and `skills/`.
