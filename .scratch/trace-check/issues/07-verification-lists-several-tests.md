# 07: A `test:` Verification can list several tests

GitHub issue: https://github.com/Stoops-ML/stoops-skills/issues/11

**What to build:** Let a `test:` Verification name several tests, written `test: <path> "<name>"; <path> "<name>"…`, and have the trace check resolve each entry on its own. Today `verification()` in `lib/trace-check.sh` reads the whole line as one path and one name (the name runs to the last `"` on the line), so a second entry becomes part of the first name and never resolves. The drift check then denies any commit that edits that requirement, and no trailer gets past it.

A single test was never a decision. Ticket 03 described the criterion as "the file and the case name", following its one-test example. Other text already expects a list: rule 5 in `templates/claude-md-section.md` ("Add that test to the requirement's Verification if it isn't listed") and `skills/conform/draft-area.md`'s Done-when ("every test that exercises the Area is on a requirement's Verification"). Writing one `- Verification:` line per test doesn't work either: `lib/req-check.sh --attributes` reads only the first one and silently ignores the rest (`tests/req-check.test.sh`, "a second one is ignored"). That stays as it is.

**Blocked by:** none

**Status:** ready-for-agent

- [ ] Parsing: after `test:`, the criterion is one or more `<path> "<name>"` entries separated by `;`. A name ends at a `"` followed by optional whitespace and then `;` or the end of the line, so a name may contain `"` (ticket 02's case still resolves) but not `";`. A single entry is read exactly as today (`tests/trace-check.test.sh`)
- [ ] Direction 1: each entry resolves on its own. A requirement with one broken entry gets one finding for that entry (`<path> is not a tracked file`, `<path> is missing from the working tree` or `no test "<name>" in <path>`, the same reasons as today); its good entries give none. Two broken entries give two findings, in entry order (same test)
- [ ] `cannot parse Verification` for an empty entry (`;;`, a trailing `;`), an entry with no path or no quoted name, text after a closing `"` that isn't `;` (as now), and `TBD` as one entry of a list. `test: TBD` alone is unchanged (same test)
- [ ] Direction 3: every path named by any entry, including on retired requirements, is read as a test file (same test)
- [ ] The issue's reproduction passes. A requirement whose list resolves at `HEAD` is committed with an edited Source line, and the drift check allows it. Adding a third, mistyped entry is denied with that entry's finding (`tests/drift-check.test.sh`)
- [ ] `templates/requirements-readme.md`: the Verification bullet gives the list form, `test: <path> "<name>"[; <path> "<name>"]…`, and says a test name can't contain `";`. The format marker moves to v7, along with every place the conform skill states the current version (`bash tests/templates.test.sh`)
- [ ] `GLOSSARY.md` **Pass criterion** says "one or more named test cases". `skills/conform/draft-area.md` Draft rules: when several existing tests cover the behaviour, list each one (manual: read the text)
- [ ] Trial: a re-run of `/conform` on `conform-trial-setup.sh <dir> --installed` upgrades the README to v7 (`conform-rerun-check.sh <repo> <before> upgrade`)
- [ ] `bash tests/all.sh` passes; give the `drift-check.test.sh` pass count in the notes

## Notes

- The issue proposes the non-greedy `"([^"]+)"` for names. This ticket doesn't use it, because it would break ticket 02's deliberate support for names that contain `"`. Ending a name at `"` followed by `;` or the end of the line keeps that support.
- Findings are compared as text between `HEAD` and the index, so reporting per entry means an existing broken entry stays hidden when someone adds a good one, and only new broken entries are denied. That's the behaviour story 4 of the spec asks for.
- A format change needs a release. Bump the plugin's minor version afterwards in a commit of its own, as ticket 06 did.
