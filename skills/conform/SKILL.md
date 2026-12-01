---
name: conform
description: Bring an existing repo onto the stoops-skills spec-driven workflow. Use when the user wants to conform a repo, adopt Requirements, or upgrade the installed conventions.
disable-model-invocation: true
---

# Conform

Bring this repo onto the spec-driven workflow: propose its Areas, `.drift-ignore` patterns and Legacy ID patterns, then install the conventions in one commit. That commit switches the drift check on. Terms (Area, Legacy ID, Requirements) are defined in the plugin's `GLOSSARY.md`; the installed text lives in `${CLAUDE_PLUGIN_ROOT}/templates/`.

This version covers the first run: the install commit, then drafting and reviewing Areas one at a time. Re-runs aren't built yet.

## 1. Prerequisite

Apply `${CLAUDE_PLUGIN_ROOT}/references/matt-setup.md`. If Matt's setup hasn't run, say what it says and stop: write nothing, and never write Matt's docs.

If `docs/requirements/README.md` already exists, the install has run. If `.scratch/conform/progress.md` lists a `pending` or `drafted` Area, go straight to step 6 for it. Otherwise tell the user re-runs aren't built yet, and stop without changes.

Also stop if the working tree has uncommitted changes to files the install would write (the instructions file, `CODING_STANDARDS.md`, anything under `docs/requirements/`), so the install commit holds only this skill's changes. Ask the user to commit or stash them.

## 2. Propose Areas

Read the repo: tracked files (`git ls-files`), module layout, `GLOSSARY.md`, the instructions file, and how tests are grouped. Propose Areas, each with:

- a three-letter code, `[a-z]{3}`, mnemonic and unique
- a name and a one-line scope
- source paths as gitignore-style patterns anchored at the repo root (`/src/auth/`, `/bin/export.sh`)

Rules:

- Every non-exempt tracked source path is in exactly one Area, or in an explicit "ignored" list the user approves. Exempt paths are those the drift check never counts: the `DEFAULT_EXEMPT` patterns in `${CLAUDE_PLUGIN_ROOT}/hooks/drift-check.sh` (read them there; they cover tests, lockfiles, docs and plumbing). Manifests such as `package.json` and `pyproject.toml` are not exempt: give them an Area or ignore them.
- Prefer a few coherent Areas to many tiny ones. Use glossary terms for names where they fit.
- Check coverage mechanically: for every tracked, non-exempt path, confirm exactly one Area pattern (or the ignored list) matches it. Show any path matched by none or by two, and fix the proposal.

Show a table (code, name, scope, paths) plus the ignored list. The user edits it; iterate until they approve. Write nothing yet.

## 3. Propose `.drift-ignore` patterns

Look for generated code, vendored directories, fixtures and tracked build output (`dist/`, `vendor/`, `*.min.js`, generated clients, snapshot or fixture directories not already exempt). Propose gitignore-syntax patterns, each under a `#` comment saying why. Only patterns the user approves are written. Paths already in the ignored list from step 2 belong here too.

## 4. Find Legacy IDs

Scan tests, docs and code comments (not commit messages, not tracker references such as issue links or `#123`) for ID-shaped tokens with Grep, using `\b[A-Z]{2,}-\d+\b` (this also covers `REQ-12`, `FR-3`, `US-7`). Group them into patterns (for example `AUTH-\d+`), and show each pattern with its match count and two or three example tokens with file locations. Ask which patterns are requirement IDs. Skip things that are obviously not, such as `UTF-8` or `ISO-8601`. Record only the confirmed ones.

## 5. Install, in one commit

Write these, then commit them together. Use Edit/Write for all files. Write `docs/requirements/README.md` last and commit straight after: the drift check switches on when that file exists, so a half-finished install would block the user's own commits. If anything fails before the commit, delete the files written so far (and revert the instructions file) and tell the user.

1. **Instructions section.** In the instructions file named by the setup check, add `${CLAUDE_PLUGIN_ROOT}/templates/claude-md-section.md` verbatim immediately before the next `##` heading after Matt's `## Agent skills` section, or at the end of the file if there is none, so it never lands inside Matt's `###` subsections. Match the file's line endings: if it uses CRLF, write the section with CRLF too, so the file doesn't end up mixed. If the stoops markers are already there, stop: this repo was already installed.
2. **`docs/requirements/README.md`**, written after items 3 to 5, from `${CLAUDE_PLUGIN_ROOT}/templates/requirements-readme.md`. Replace `{{AREA_ROWS}}` with one table row per approved Area: `| aut | Authentication | authentication.md | <scope> |`. Area file names are lowercase kebab-case of the Area name and must be unique (rename on a clash). Scopes are one line, with `|` written as `\|`. Don't create the area files yet.
3. **`CODING_STANDARDS.md`**: only if it doesn't exist, create it with a `# Coding standards` heading and the text of `${CLAUDE_PLUGIN_ROOT}/templates/coding-standards-requirements.md`. If it exists, leave it untouched, even if it has no `## Requirements` section, and tell the user the text is in the plugin if they want it.
4. **`docs/requirements/.drift-ignore`**: the approved patterns from step 3, each under its comment, then a final block in this form (it must stay last, running to the end of the file):

   ```
   # conform: pending areas
   # aut: Authentication
   /src/auth/
   # cfg: Configuration
   /src/config/
   ```

   List every approved Area in the block. The ignored list's paths go above the block, with the approved patterns, not in it. The block is what keeps the drift check quiet in Areas nobody has reviewed yet.
5. **`.scratch/conform/progress.md`**, in this form:

   ```markdown
   # Conform progress

   Format version: v1

   ## Areas

   Suggested order, core and well-tested Areas first. The user may change it.

   1. aut — Authentication — pending
      - paths: /src/auth/
   2. cfg — Configuration — pending
      - paths: /src/config/

   ## Legacy ID patterns

   - `AUTH-\d+` (e.g. AUTH-12 in tests/auth.test.ts)

   ## Open items

   - none yet
   ```

   Suggest the order from how central each Area is (imported by others) and how well tested it is. Show it and let the user change it before writing. States are `pending`, `drafted`, `reviewed`. If `.scratch/` is ignored by git, say so and tell the user the progress file won't be committed.

Then commit: stage with `git add` in one command and run `git commit -m` in a separate one, with no paths and no `-a`, because the drift check denies commits it can't see. Every installed file is exempt, so no trailer is needed. Message: `Install stoops-skills Requirements conventions`, with a body naming the Areas.

After the commit, report: the drift check is on; Areas are all pending, so nothing is blocked until an Area is reviewed; the next step is drafting the first Area (step 6).

## 6. Draft and review one Area

After the install commit, continue straight on with the next `pending` Area from `.scratch/conform/progress.md` (the order the user agreed), unless the user names another. One Area per commit; one or a few small Areas per session. A later session starts here too: read `progress.md` and take the next pending Area (or finish a `drafted` one). Refreshing conventions and changing the Area plan on a re-run aren't built yet.

Stop first if the working tree has uncommitted changes to the Area's source files or to area files and `.drift-ignore` of other Areas, so the Area commit holds only this skill's changes. The Area's own draft file and `progress.md` are expected to be uncommitted when resuming a `drafted` Area: read the draft and carry on with review.

### Draft

Read the Area's code (its paths in `progress.md`), the tests that exercise it, and the docs that mention it. Write `docs/requirements/<file>.md`, using the file name from the README's area table, in the README's format: a header (Area name, code, one-paragraph scope), then `## Requirements`, a flat list in ID order.

- Attributes go in the README's fixed order: Status, Rationale, Verification, Source, Legacy ID.
- Every requirement is `proposed` while drafting, with a real ID: `req-<code>-<nnn>`, zero-padded, from `001`, unique in the Area.
- **Code wins.** A requirement states what the code does now. When docs or tests disagree with the code, follow the code and note the conflict for review. Never write the conflict into a requirement.
- One "shall" and one behaviour per requirement. Error or rejection behaviour is its own requirement.
- **Source**: `conform (derived from code)`, or the path of the doc the requirement drew on.
- **Rationale**: write one only when a doc, comment or test name states the reason. Otherwise `unknown (derived from code)`. Never invent a reason.
- **Verification**: if an existing test covers the behaviour, `test: <path> "<test name exactly as it is>"`. Otherwise `test: TBD`. Never rename a test, and never put the Requirement ID into an existing test.
- **Legacy ID**: for each pattern in `progress.md`, map the tokens found near this Area's code, tests and docs onto the requirement they describe. One requirement can carry several (comma-separated); one Legacy ID can appear on several requirements when it was split. Don't invent a token.

### Check

Before showing anything, run the checks from the repo's `CODING_STANDARDS.md` `## Requirements` section on the draft, and fix what they find:

- Per requirement: one "shall", one behaviour, a real rationale (not a restatement of the statement).
- Across the file: contradictions, duplicates, failure behaviour nobody specified (a failure path in the code with no requirement of its own).

### Review

Show the draft requirement by requirement, with its evidence (file and test) and these lists:

- **Conflicts**: where code disagrees with a doc or test, what each says, and that the draft follows the code.
- **Stale docs**: docs that describe behaviour the code doesn't have.
- **Suspected bugs**: code that looks wrong rather than just different from its docs or tests.
- **Unknown rationales.**

The user edits wording, splits, merges, drops, or answers rationales. Iterate until they approve the file. Nothing is written as approved before that. Set `progress.md` to `drafted` once the draft file is written and the review is under way, so a lost session can resume.

### On approval

Set each requirement's status from its evidence:

| Evidence | Status | Verification |
|---|---|---|
| a test covers it | `implemented` | `test: <path> "<name as it is>"` |
| nothing covers it | `approved` | `test: TBD`, or an honest `inspection: <criterion>` when a test isn't the right check. Add it to the gap list |
| rationale is `unknown (derived from code)` | stays `proposed`, whatever its coverage | as above |

A requirement that is both uncovered and has an unknown rationale stays `proposed`, and still goes on the gap list.

### File issues

Issues go in the tracker `docs/agents/issue-tracker.md` describes, with the role label from `docs/agents/triage-labels.md` for `needs-triage`. In the local-markdown tracker that is a file under `.scratch/conform/issues/` with a `Status: needs-triage` line.

- **One bug issue per suspected bug** the user agrees is one: what the code does, what the doc or test says, and the requirement that follows the code.
- **One verification-gaps issue for the Area**: the gap list, each as requirement ID, title, and the behaviour a test needs to check. Skip it when there are no gaps.

### Bookkeeping and commit

1. In `.drift-ignore`, remove this Area's `# <code>: <name>` comment and its path lines from the `# conform: pending areas` block. If the block is then empty, remove the block header too.
2. In `progress.md`, set the Area to `reviewed`. Add the stale docs to a cleanup list under `## Open items`, with the gap issue and bug issues, and any unresolved conflicts.
3. Commit the area file and `.drift-ignore` in one commit (plus the issue files and `progress.md`, whenever git tracks them; if `.scratch/` is ignored, say so). Stage with `git add` in one command and `git commit -m` in a separate one, no paths and no `-a`. Every file in it is exempt, so no trailer is needed. Message: `Conform <Area name>: requirements reviewed`, with a body counting requirements by status and naming the issues filed.

The commit comes after the issues are filed, so the area file can be corrected if filing shows a mistake.

Then report: the Area, requirement counts by status, gap and bug issues filed, the cleanup list, and the next pending Area.
