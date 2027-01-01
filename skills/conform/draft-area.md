# Draft and review one Area

Step 6 of `/conform`, read from `SKILL.md`. Terms (Area, Legacy ID, Pass criterion) are in the plugin's `GLOSSARY.md`; the requirement format is in the repo's `docs/requirements/README.md`. An area file's `Verification` attribute is a method plus a pass criterion.

**An Area of a Component** (its entry in `progress.md` has a `component:` line) follows `${CLAUDE_PLUGIN_ROOT}/skills/conform/components.md` "Rules for every step". Below, its files are the Component's:

- The area file is `<component>/docs/requirements/<file>.md`, its row is in the Component's README, and its ignore file is `<component>/docs/requirements/.drift-ignore`. The format and conventions are still the root `docs/requirements/README.md`'s.
- Its paths are relative to the Component; leave out the files of a Component nested inside.
- In the area file, write every path relative to the Component: `test:` paths, `Source:` paths (the `@ <sha>` form too) and ADR links, with `../` for a doc outside it. A `test:` path can't leave the Component, as the trace check reports it as not a tracked file: when only a test outside it covers a behaviour, write `test: TBD` and list that test for review.
- Its bug and verification-gaps issues go in `<component>/.scratch/conform/issues/`, numbered after the highest one there. `progress.md` stays at the root, and names them by their paths from the repo root.

Stop first if the working tree has uncommitted changes to the Area's source files or to area files and `.drift-ignore` of other Areas, so the Area commit holds only this skill's changes. The Area's own draft file and `progress.md` are expected to be uncommitted when resuming a `drafted` Area: read the draft and carry on with review.

### Draft

Read the Area's code (its paths in `progress.md`), the tests that exercise it, and the docs that mention it. Write `docs/requirements/<file>.md`, using the file name from the README's area table, in the README's format: a header (Area name, code, one-paragraph scope), then `## Requirements`, a flat list in ID order. Once the file is written, set the Area to `drafted` in `progress.md`, so a lost session can resume.

- Attributes go in the README's fixed order: Status, Rationale, Verification, Source, Legacy ID.
- Every requirement is `proposed` while drafting, with a real ID: `req-<code>-<nnn>`, zero-padded, from `001`, unique in the Area.
- **Code wins.** A requirement states what the code does now. When docs or tests disagree with the code, follow the code and note the conflict for review. Never write the conflict into a requirement.
- Write each requirement to pass the Check below. Error or rejection behaviour is its own requirement.
- **Source**: `conform (derived from code)`, or `<path> @ <sha>` for the doc the requirement drew on, `<sha>` being the commit at `HEAD` when you read the doc (`git rev-parse HEAD`). Read the committed doc: if it has uncommitted changes, ask the user to commit them first, so the pin holds the text you read.
- **Rationale**: write one only when a doc, comment or test name states the reason. Otherwise `unknown (derived from code)`. Never invent a reason.
- **ADR link**: read `docs/adr/` once per Area you draft (skip it when the directory doesn't exist). For an Area of a Component, read the ADRs of both, the Component's and the root's (`<component>/docs/adr/` and `docs/adr/`); a root ADR's link is written with `../` from the Component. Where an ADR clearly states why a requirement exists, end its Rationale with `See docs/adr/<NNNN-slug.md>`, and let that ADR's stated reason count as the rationale. Never link an ADR that merely touches the topic. Only `pending` or `drafted` Areas get links; leave `reviewed` Areas alone unless the user asks.
- **Verification**: a test covers a behaviour only when its body asserts it. Read each candidate test's body; its name, comments and any ID in them only make it a candidate. If an existing test covers the behaviour, `test: <path> "<test name exactly as it is>"`; when several do, list each one, `test: <path> "<name>"; <path> "<name>"`. Otherwise `test: TBD`. Never rename a test, and never put the Requirement ID into an existing test.
- **Legacy ID**: for each pattern in `progress.md`, map the tokens found near this Area's code, tests and docs onto the requirement they describe. One requirement can carry several (comma-separated); one Legacy ID can appear on several requirements when it was split. Don't invent a token.

### Check

Before showing anything, check the draft and fix what the checks find:

1. Run `bash ${CLAUDE_PLUGIN_ROOT}/lib/req-check.sh docs/requirements/<file>.md`. Each line it prints, `<file>: <req-id>: <n> "shall"s`, is a requirement whose Statement has more than one "shall": split it into one requirement per "shall", giving each new one the next free Requirement ID. Exit 2 is an error its message names, such as a heading that isn't `### req-<code>-<nnn>: <title>`: fix it. Run the script again after every change to the file.
2. Run the checks from the repo's `CODING_STANDARDS.md` `## Requirements` section, or, when the repo has none, from the plugin's copy, `${CLAUDE_PLUGIN_ROOT}/templates/coding-standards-requirements.md`:
   - Per requirement: a Statement with a "shall", one behaviour, a real rationale (not a restatement of the Statement).
   - Across the file: contradictions, duplicates, failure behaviour nobody specified (a failure path in the code with no requirement of its own).
3. Run `bash ${CLAUDE_PLUGIN_ROOT}/lib/trace-check.sh` from the repo root. It reads the whole repo, untracked draft included, and prints `<file>: <req-id>: <reason>` per broken trace, with every path from the repo root. The Area's findings are the lines whose `<file>` is `docs/requirements/<file>.md` (`<component>/docs/requirements/<file>.md` in a Component, the path to give `req-check.sh` too), and the lines for a test file whose `<req-id>` is `req-<code>-<nnn>` with this Area's area code; the others belong to other Areas. Fix each in the draft: correct a mistyped path or test name in a Verification to the test as it is, or, where no test covers the requirement, write `test: TBD`. A test citing an ID the draft lacks: when the test checks a behaviour the draft has under another ID, or one it is missing, renumber or add that requirement; otherwise list the citation under **Unresolved citations** for review. Exit 2 naming a file it can't parse is a draft error: fix it; any other error, stop and report it. Run the script again after every change to the file.

Done when:

- `req-check.sh` exits 0 on the file as it stands after the last fix;
- every `trace-check.sh` finding for the Area is fixed, or listed as **Unresolved citations** for review;
- every failure path in the Area's code has a requirement of its own;
- every test that exercises the Area is on a requirement's Verification, or listed as **Tests with no requirement** or **Tests that don't assert their behaviour** for review;
- every token matching a `progress.md` Legacy ID pattern near the Area is on a requirement, or listed as **Unmapped Legacy IDs** for review.

### Review

Show the draft requirement by requirement, with its evidence (file and test) and these lists:

- **Conflicts**: where code disagrees with a doc or test, what each says, and that the draft follows the code.
- **Stale docs**: docs that describe behaviour the code doesn't have.
- **Suspected bugs**: code that looks wrong rather than just different from its docs or tests.
- **Unknown rationales.**
- **Tests that don't assert their behaviour**: each test whose name or comments claim a behaviour its body doesn't assert, with what it does assert and the requirement it appears to be for.
- **Tests with no requirement**, **Unmapped Legacy IDs** and **Unresolved citations**, from the Check. For each unresolved citation the user decides: a requirement for it, or a fix to the test's citation in its own commit before the Area commit (this skill never edits a test).

The user edits wording, splits, merges, drops, or answers rationales. Iterate until they approve the file. Nothing is written as approved before that.

### On approval

Set each requirement's status from its evidence:

| Evidence | Status | Verification |
|---|---|---|
| a test covers it | `implemented` | `test: <path> "<name as it is>"` |
| nothing covers it | `approved` | `test: TBD`, or an honest `inspection: <criterion>` when a test isn't the right check. It is a verification gap |
| rationale is `unknown (derived from code)` | stays `proposed`, whatever its coverage; if nothing covers it, it is still a verification gap | the covering test as in row 1, else `test: TBD` |

### File issues

File them in the tracker and with the label that step 1 of `SKILL.md` gives. In the local-markdown tracker that is a file under `.scratch/conform/issues/` with a `Status: needs-triage` line.

- **One bug issue per suspected bug** the user agrees is one: what the code does, what the doc or test says, and the requirement that follows the code.
- **One verification-gaps issue for the Area**: each verification gap (table above) as requirement ID, title, and the behaviour a test needs to check; then the **Tests that don't assert their behaviour**, each by path and test name, so they can be fixed. Skip it when both are empty.

### Bookkeeping and commit

1. Run `bash ${CLAUDE_PLUGIN_ROOT}/lib/trace-check.sh` again on the approved file, and go on only when it reports nothing for the Area (it may still exit 1 for other Areas). Fix what it reports as in the Check, showing the user any change to an approved requirement.
2. In `.drift-ignore`, remove this Area's `# <code>: <name>` comment and its path lines from the `# conform: pending areas` block. If the block is then empty, remove the block header too.
3. In `progress.md`, set the Area to `reviewed`. Add the stale docs to a cleanup list under `## Open items`, with the gap issue and bug issues, and any unresolved conflicts.
4. Commit the area file and `.drift-ignore` in one commit (plus the issue files and `progress.md`, whenever git tracks them; if `.scratch/` is ignored, say so). Stage with `git add` in one command and `git commit -m` in a separate one, no paths and no `-a`. Every file in it is exempt, so no trailer is needed. Message: `Conform <Area name>: requirements reviewed`, with a body counting requirements by status and naming the issues filed.

The commit comes after the issues are filed, so the area file can be corrected if filing shows a mistake.

Then report: the Area, requirement counts by status, gap and bug issues filed, the cleanup list, and the next pending Area. When none is left, check step 9's "When to offer" in `SKILL.md`.
