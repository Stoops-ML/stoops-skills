---
name: conform
description: Bring an existing repo onto the stoops-skills spec-driven workflow. Use when the user wants to conform a repo, adopt Requirements, or upgrade the installed conventions.
disable-model-invocation: true
---

# Conform

Bring this repo onto the spec-driven workflow: propose its Components when it is a monorepo, its Areas, `.drift-ignore` patterns and Legacy ID patterns, then install the conventions in one commit. That commit switches the drift check on. Terms (Area, Legacy ID, Requirements) are defined in the plugin's `GLOSSARY.md`; the installed text lives in `${CLAUDE_PLUGIN_ROOT}/templates/`.

This covers the first run (the install commit, then drafting and reviewing Areas one at a time) and re-runs (step 7). What differs in a monorepo is in `${CLAUDE_PLUGIN_ROOT}/skills/conform/components.md`.

## 1. Prerequisite

Apply `${CLAUDE_PLUGIN_ROOT}/references/matt-setup.md`. If Matt's setup hasn't run, say what it says and stop: write nothing, and never write Matt's docs. (The one exception is the ADR pass, step 8, which fixes filenames and titles under `docs/adr/` after the user approves the list.)

Every issue `/conform` files goes in the tracker `docs/agents/issue-tracker.md` describes, with the role label `docs/agents/triage-labels.md` gives for `needs-triage`; when that doc is absent, the label is `needs-triage`.

If `docs/requirements/README.md` already exists, the install has run: this is a re-run, so go to step 7 and skip steps 2 to 5.

Otherwise, stop if the working tree has uncommitted changes to files the install would write (the instructions file, `CODING_STANDARDS.md`, anything under a `docs/requirements/`, the root's or a subfolder's), so the install commit holds only this skill's changes. Ask the user to commit or stash them.

Then read `${CLAUDE_PLUGIN_ROOT}/skills/conform/no-source.md` and follow it: it tests whether the repo has source and, if not, replaces steps 2 to 4 and 6 and changes step 5.

## 2. Propose Areas

**Components first.** Read `${CLAUDE_PLUGIN_ROOT}/skills/conform/components.md` and follow its "Find and propose". When the user has approved a list of Components, its "Rules for every step", "Proposing Areas" and "Install" apply on top of steps 2 to 5.

Read the repo: tracked files (`git ls-files`), module layout, `GLOSSARY.md`, the instructions file, and how tests are grouped. Propose Areas, each with:

- a three-letter code, `[a-z]{3}`, mnemonic and unique
- a name and a one-line scope
- source paths as gitignore-style patterns anchored at the repo root (`/src/auth/`, `/bin/export.sh`)

Rules:

- Every non-exempt tracked source path is in exactly one Area, or in an explicit "ignored" list the user approves. Exempt paths are those the drift check never counts: anything under a `.scratch/` at any depth, and the `DEFAULT_EXEMPT` patterns in `${CLAUDE_PLUGIN_ROOT}/hooks/drift-check.sh` with the test-file patterns it loads from `${CLAUDE_PLUGIN_ROOT}/lib/test-patterns.gitignore` (read them there; together they cover tests, lockfiles, docs and plumbing). Manifests such as `package.json` and `pyproject.toml` are not exempt: give them an Area or ignore them.
- Prefer a few coherent Areas to many tiny ones. Use glossary terms for names where they fit.
- Check coverage mechanically: for every tracked, non-exempt path, confirm exactly one Area pattern (or the ignored list) matches it. Show any path matched by none or by two, and fix the proposal.

Show a table (code, name, scope, paths) plus the ignored list. The user edits it; iterate until they approve. Write nothing yet.

## 3. Propose `.drift-ignore` patterns

Look for generated code, vendored directories, fixtures and tracked build output (`dist/`, `vendor/`, `*.min.js`, generated clients, snapshot or fixture directories not already exempt). Propose gitignore-syntax patterns, each under a `#` comment saying why. Only patterns the user approves are written. Paths already in the ignored list from step 2 belong here too.

## 4. Find Legacy IDs and legacy requirements docs

Scan tests, docs and code comments (not commit messages, not tracker references such as issue links or `#123`) for ID-shaped tokens with Grep, using `\b[A-Z]{2,}-\d+\b` (this also covers `REQ-12`, `FR-3`, `US-7`). Group them into patterns (for example `AUTH-\d+`), and show each pattern with its match count and two or three example tokens with file locations. Ask which patterns are requirement IDs. Skip things that are obviously not, such as `UTF-8` or `ISO-8601`. Record only the confirmed ones.

Once the patterns are confirmed, propose the repo's legacy requirements docs: tracked docs (not source or tests) that hold a token matching a confirmed pattern, plus files in doc directories that read as requirements documents, such as `docs/specs/`. Grep can't read binary docs (`.docx`, `.pdf`), so judge those by name and directory, wherever they are. Draw candidates only from outside `.scratch/`, `docs/requirements/`, `docs/stories/`, `docs/adr/` and `docs/agents/`, which hold the workflow's own files (Specs, stories files, ADRs). Show each candidate with why it is on the list (the Legacy IDs it holds, or its directory). The user edits the list until they confirm it; record only the confirmed paths. An empty list is a valid answer.

## 5. Install, in one commit

Write these in order, then commit them together. Use Edit/Write for all files. Commit straight after writing `docs/requirements/README.md` (item 5): the drift check switches on when that file exists, so a half-finished install would block the user's own commits. If anything fails before the commit, delete the files the install created, revert the ones it changed (the instructions file, `CODING_STANDARDS.md`) and tell the user.

1. **Instructions section.** In the instructions file named by the setup check, add `${CLAUDE_PLUGIN_ROOT}/templates/claude-md-section.md` verbatim immediately before the next `##` heading after Matt's `## Agent skills` section, or at the end of the file if there is none, so it never lands inside Matt's `###` subsections. Match the file's line endings: if it uses CRLF, write the section with CRLF too, so the file doesn't end up mixed. If the stoops markers are already there, stop: this repo was already installed.
2. **`CODING_STANDARDS.md`**: if it doesn't exist, create it with a `# Coding standards` heading and the text of `${CLAUDE_PLUGIN_ROOT}/templates/coding-standards-requirements.md`. If it exists with no `## Requirements` section, show the user that text and append it only on a yes: at the end of the file, after a blank line, in the file's line endings, with the rest of the file unchanged. After a no, or when the section is already there, leave the file as it is.
3. **`docs/requirements/.drift-ignore`**: the approved patterns from step 3, each under its comment, then a final block in this form (it must stay last, running to the end of the file):

   ```
   # conform: pending areas
   # aut: Authentication
   /src/auth/
   # cfg: Configuration
   /src/config/
   ```

   List every approved Area in the block. The ignored list's paths go above the block, with the approved patterns, not in it. The block is what keeps the drift check quiet in Areas nobody has reviewed yet.
4. **`.scratch/conform/progress.md`**, in this form:

   ```markdown
   # Conform progress

   Format version: v15

   ## Areas

   Suggested order, core and well-tested Areas first. The user may change it.

   1. aut — Authentication — pending
      - paths: /src/auth/
   2. cfg — Configuration — pending
      - paths: /src/config/
      - component: packages/api

   ## Legacy ID patterns

   - `AUTH-\d+` (e.g. AUTH-12 in tests/auth.test.ts)

   ## Legacy requirements docs

   State: pending

   - docs/specs/auth.md

   ## ADRs

   State: pending

   ## Open items

   - none yet
   ```

   Only an Area of a Component has a `component:` line. Write the `## Legacy requirements docs` section, with the paths confirmed in step 4, only when that list is non-empty. When tickets must land before the docs can go, the section also takes a `Blocked by: NN, NN` line under `State:`, naming tickets in `.scratch/conform/issues/`, a ticket elsewhere by its path from the repo root (step 9). Write the `## ADRs` section only when `docs/adr/` exists, at the root or in a Component; the ADR pass (step 8) keeps it up to date. Suggest the order from how central each Area is (imported by others) and how well tested it is. Show it and let the user change it before writing. States are `pending`, `drafted`, `reviewed`. If `.scratch/` is ignored by git, say so and tell the user the progress file won't be committed.
5. **`docs/requirements/README.md`**, last, from `${CLAUDE_PLUGIN_ROOT}/templates/requirements-readme.md`. Replace `{{AREA_ROWS}}` with one table row per approved Area: `| aut | Authentication | authentication.md | <scope> | /src/auth/ |`. The last cell holds the Area's approved paths from step 2, comma-separated. Area file names are lowercase kebab-case of the Area name and must be unique (rename on a clash). Scopes are one line, with `|` written as `\|`. Don't create the area files yet.

Then commit: stage with `git add` in one command and run `git commit -m` in a separate one, with no paths and no `-a`, because the drift check denies commits it can't see. Every installed file is exempt, so no trailer is needed. Message: `Install stoops-skills Requirements conventions`, with a body naming the Areas.

After the commit, run the ADR pass (step 8), then for a repo with source, report: the drift check is on; Areas are all pending, so nothing is blocked until an Area is reviewed; the next step is drafting the first Area (step 6), which the user can start now or in a later session.

## 6. Draft and review one Area

Read `${CLAUDE_PLUGIN_ROOT}/skills/conform/draft-area.md` and follow it for the next `pending` Area in `.scratch/conform/progress.md` (the order the user agreed), or the Area the user names, or the `drafted` one a lost session left behind. One Area per commit.

## 7. Re-runs

Read `${CLAUDE_PLUGIN_ROOT}/skills/conform/rerun.md` and follow it. It covers adding Components and moving a root-only install into them, a partly conformed repo (refresh the conventions, report progress, adjust pending Areas, continue with step 6) and a fully conformed one (upgrade the conventions only when the format version is behind). Both end with the ADR pass (step 8), then the retire offer (step 9).

## 8. ADR pass

Read `${CLAUDE_PLUGIN_ROOT}/skills/conform/adr-pass.md` and follow it: it fixes the filenames and titles of existing ADRs in `docs/adr/` (the root's and each Component's), in its own commit after the install commit, and skips quietly when there is no such directory. On a first run it comes right after the install commit, before step 6, so drafting can link requirements to the ADRs.

## 9. Retire legacy requirements docs

**When to offer.** Check this straight after the commit of an Area (step 6) and at the end of a re-run (step 7). Offer the step when every Area in `.scratch/conform/progress.md` is `reviewed` and its `## Legacy requirements docs` section says `State: pending` or `State: drafted`. While the section's `Blocked by:` line names an open ticket (the plugin's `GLOSSARY.md`) wherever it is filed (a bare number is one in the root's `.scratch/conform/issues/`; any other ticket, a Component's included, is named by its path from the repo root), say in one line which tickets it waits for instead of offering it. When the state is `kept`, say nothing. When `progress.md` exists with every Area reviewed but has no such section (a repo conformed before v5, or one whose list was empty), say in one line that the user can ask for the retire step. Otherwise there is nothing to offer.

The user may also ask for the step at any time once every Area is reviewed, whatever the state. When they accept or ask, read `${CLAUDE_PLUGIN_ROOT}/skills/conform/retire.md` and follow it; when they decline, follow its "Decline".
