# 07: A `test:` Verification can list several tests

GitHub issue: https://github.com/Stoops-ML/stoops-skills/issues/11

**What to build:** Let a `test:` Verification name several tests, written `test: <path> "<name>"; <path> "<name>"…`, and have the trace check resolve each entry on its own. Today `verification()` in `lib/trace-check.sh` reads the whole line as one path and one name (the name runs to the last `"` on the line), so a second entry becomes part of the first name and never resolves. The drift check then denies any commit that edits that requirement, and no trailer gets past it.

A single test was never a decision. Ticket 03 described the criterion as "the file and the case name", following its one-test example. Other text already expects a list: rule 5 in `templates/claude-md-section.md` ("Add that test to the requirement's Verification if it isn't listed") and `skills/conform/draft-area.md`'s Done-when ("every test that exercises the Area is on a requirement's Verification"). Writing one `- Verification:` line per test doesn't work either: `lib/req-check.sh --attributes` reads only the first one and silently ignores the rest (`tests/req-check.test.sh`, "a second one is ignored"). That stays as it is.

**Blocked by:** none

**Status:** resolved

- [x] Parsing: after `test:`, the criterion is one or more `<path> "<name>"` entries separated by `;`. A name ends at a `"` followed by optional whitespace and then `;` or the end of the line, so a name may contain `"` (ticket 02's case still resolves) but not `";`. A single entry is read exactly as today (`tests/trace-check.test.sh`)
- [x] Direction 1: each entry resolves on its own. A requirement with one broken entry gets one finding for that entry (`<path> is not a tracked file`, `<path> is missing from the working tree` or `no test "<name>" in <path>`, the same reasons as today); its good entries give none. Two broken entries give two findings, in entry order (same test)
- [x] `cannot parse Verification` for an empty entry (`;;`, a trailing `;`), an entry with no path or no quoted name, text after a closing `"` that isn't `;` (as now), and `TBD` as one entry of a list. `test: TBD` alone is unchanged (same test)
- [x] Direction 3: every path named by any entry, including on retired requirements, is read as a test file (same test)
- [x] The issue's reproduction passes. A requirement whose list resolves at `HEAD` is committed with an edited Source line, and the drift check allows it. Adding a third, mistyped entry is denied with that entry's finding (`tests/drift-check.test.sh`)
- [x] `templates/requirements-readme.md`: the Verification bullet gives the list form, `test: <path> "<name>"[; <path> "<name>"]…`, and says a test name can't contain `";`. The format marker moves to v7, along with every place the conform skill states the current version (`bash tests/templates.test.sh`)
- [x] `GLOSSARY.md` **Pass criterion** says "one or more named test cases". `skills/conform/draft-area.md` Draft rules: when several existing tests cover the behaviour, list each one (manual: read the text)
- [x] Trial: a re-run of `/conform` on `conform-trial-setup.sh <dir> --installed` upgrades the README to v7 (`conform-rerun-check.sh <repo> <before> upgrade`)
- [x] `bash tests/all.sh` passes; give the `drift-check.test.sh` pass count in the notes

## Notes

- The issue proposes the non-greedy `"([^"]+)"` for names. This ticket doesn't use it, because it would break ticket 02's deliberate support for names that contain `"`. Ending a name at `"` followed by `;` or the end of the line keeps that support.
- Findings are compared as text between `HEAD` and the index, so reporting per entry means an existing broken entry stays hidden when someone adds a good one, and only new broken entries are denied. That's the behaviour story 4 of the spec asks for.
- A format change needs a release. Bump the plugin's minor version afterwards in a commit of its own, as ticket 06 did.
- Parsing is in `verification()` in `lib/trace-check.sh`: entries are read one after another with `\G\s*([^";]*?)\s*"(.+?)"\s*(;|\z)`, so a path holds no `"` or `;`, and a name ends at the first `"` followed by optional whitespace and `;` or the end. One consequence of that rule: `test: a "x" y; a "z"` is one entry whose name is `x" y; a "z`, as it was before this ticket; the name holds `"` but not `";`. Text after the last name (`"b" trailing`) is still `cannot parse Verification`.
- Trial (followed by hand from the repo root, since a nested `claude -p` is refused in auto mode): `conform-trial-setup.sh ../stoops-trial-07 --installed`, then the `/conform` re-run as `skills/conform/rerun.md` describes (partly conformed, v1 behind v7): README format part and `CLAUDE.md` section replaced, `CODING_STANDARDS.md` `## Requirements` identical to the template so left alone, no area files so no `Source:` pins, `progress.md` set to v7 and left uncommitted, no plan changes, no `docs/adr/` so the ADR pass finds nothing. The commit `Upgrade stoops-skills conventions to v7` was `allow` under `hook-try.sh`; `conform-rerun-check.sh ../stoops-trial-07 8f9e426 upgrade` passed.
- `bash tests/all.sh` passed; `drift-check.test.sh`: 197 passed, 0 failed.
- Review (Standards and Spec sub-agents, base `84bd268`):
  - A path can't contain `;`, though a single-entry Verification with one used to parse. Allowing `;` inside a path makes `test: TBD; <path> "<name>"` read as the one path `TBD; <path>` rather than `cannot parse Verification`, which breaks the TBD-in-a-list criterion, so the rule stays. It is now stated in the `lib/trace-check.sh` header and the README's Verification bullet (checked by `templates.test.sh`), and `d1listbad` covers it.
  - The comment above `verification()` now points to the header rather than repeating the name rule.
  - Kept as is: when any entry fails to parse, none of the list's paths is read in direction 3, the same as a single unparseable entry before this ticket. The requirement still gets `cannot parse Verification` unless it is retired. Each entry also reads its file again; a cache isn't worth it at this size.
  - The trial repo `../stoops-trial-07` was upgraded before the README gained the path sentence, so its README differs from the template by that clause.
