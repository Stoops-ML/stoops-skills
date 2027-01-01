# stoops-skills

A Claude Code plugin that adds a spec-driven workflow on top of [mattpocock-skills](https://github.com/mattpocock/skills), where Claude's commits are checked and reviewed against the documented Requirements.

## Install

Add this repo as a marketplace, then install the plugin from it:

```
/plugin marketplace add Stoops-ML/stoops-skills
/plugin install stoops-skills@stoops-skills
```

To use a local clone instead, for example while developing:

```
/plugin marketplace add /path/to/stoops-skills
```

Installing stoops-skills pulls in mattpocock-skills automatically. It isn't pinned to a version, so Matt's updates keep arriving. stoops-skills is tested with mattpocock-skills 1.3.1.

mattpocock-skills comes from the official `claude-plugins-official` marketplace, which Claude Code normally adds for you. If the install warns that the dependency couldn't be installed, add that marketplace and install again:

```
/plugin marketplace add anthropics/claude-plugins-official
/plugin install stoops-skills@stoops-skills
```

The skills are `/conform` and `/ticket-board`. Their full names are `/stoops-skills:conform` and `/stoops-skills:ticket-board`.

### Developing the plugin

Load the plugin straight from a checkout, next to mattpocock-skills:

```
claude --plugin-dir /path/to/mattpocock-skills --plugin-dir /path/to/stoops-skills
```

If mattpocock-skills is already installed and enabled, `claude --plugin-dir /path/to/stoops-skills` is enough.

Run the drift check's tests with Git Bash (they need only bash, perl and git). A full run takes a few minutes on Windows. Pass some text to run only the cases whose names contain it:

```
bash tests/drift-check.test.sh
bash tests/drift-check.test.sh drift-ignore
```

## The flow, idea to ship

Set up each repo first, new or existing: run `/setup-matt-pocock-skills`, then `/conform` (see [Conforming an existing repo](#conforming-an-existing-repo)). `/conform` installs the Requirements conventions; without it nothing enforces them.

Follow the diagram: it shows what **you** do, in order. It is not a map of the steps inside each skill, so what a skill or Claude does on its own, such as updating requirements or marking a ticket `resolved`, isn't drawn.

```mermaid
flowchart TD
    subgraph SETUP ["Once per repo"]
        setup["/setup-matt-pocock-skills"] --> conform["/conform"]
    end

    idea(("Idea")) --> grill["/grill-with-docs"]
    bug(["Something is broken"]) --> diag["/diagnosing-bugs"]
    issues(["Issue backlog"]) --> triage["/triage"]
    fog(["Big foggy effort"]) --> way["/wayfinder"]

    way --> spec
    grill -- "takes more than one session" --> spec
    grill -- "fits in this session: no Spec or tickets" --> impl
    triage -- "agent-ready ticket" --> impl

    subgraph REQ ["Requirements first"]
        spec["/to-spec"]
        tickets["/to-tickets"]
        impl["/implement"]
        ispec["/implement-spec"]
        spec --> tickets
        tickets -- "all tickets, in parallel" --> ispec
        tickets -- "one ticket at a time,<br/>each after /clear" --> impl
    end

    impl -- "next ticket, after /clear" --> impl
    impl --> ship["/pr or merge"]
    diag --> ship
    ispec --> ship
    ship --> retro["/retro"] --> clear["/clear"]
    clear -. next idea .-> idea

    classDef req fill:#fde68a,stroke:#b45309,color:#000
    class spec,tickets,impl,ispec req
```

Walking through it:

1. **Shape the idea.** A scoped idea goes through `/grill-with-docs`; one small enough to build in that same session goes straight to `/implement`, with no Spec or tickets. A big, foggy effort goes through `/wayfinder` first, which charts a map and then joins the flow at `/to-spec`.
2. **Write the Spec and tickets.** `/to-spec` writes the Spec and the new requirements as *proposed*. `/to-tickets` splits it into tickets; each ticket's first criterion is the requirements-first step.
3. **Implement.** Pick one of two routes. `/implement` works one ticket: requirement, then tests, then code. Pick it to review each ticket before the next one starts. `/implement-spec` works all of a Spec's tickets in one run: subagents build the unblocked ones in parallel, each in its own worktree, and their work is merged onto one integration branch. Pick it to have the whole Spec built without stopping between tickets. It reviews once, at the end, rather than after each ticket, so its tickets are marked `resolved` before the review, where `/implement` by default resolves a ticket after it is committed and reviewed. Bugs and backlog issues skip the Spec. `/diagnosing-bugs` fixes the bug itself, restoring an existing requirement or writing one. `/triage` leaves an agent-ready ticket for `/implement`. A requirement written without a Spec goes straight in as *approved*.
4. **Review and ship.** You don't run the review: after `/implement` or `/diagnosing-bugs` has committed, Claude reviews the work itself with `/mattpocock-skills:code-review`, over every commit since the one it started from. It fixes the findings in a follow-up commit, and only then resolves the ticket. If your repo's own instructions say when a ticket is resolved, they win; the review and the follow-up fixes still happen. `/implement` asks for a review before it commits, but `/code-review` compares only committed work, so Claude skips that one and reviews once, after committing. `/implement-spec` runs its own review on its integration branch. Then `/pr` or a merge lands the work. If you ever run the review yourself, type the full name: plain `/code-review` is Claude Code's built-in review, a different skill. Elsewhere in this README, `/code-review` means Matt's.
5. **Close out.** `/retro`, then `/clear` for a fresh context and the next idea.

Which skills you type yourself: `/setup-matt-pocock-skills`, `/conform`, `/grill-with-docs`, `/to-spec`, `/to-tickets`, `/implement`, `/implement-spec`, `/wayfinder`, `/triage`, `/retro` and `/clear` are user-only, so Claude can't start them and will tell you to type them. Claude can run `/diagnosing-bugs`, `/code-review`, `/prototype` and `/pr` itself. `/ticket-board` can be started by either of you.

## The requirements-first step

**Requirements** describe what each part of the system does *now*, one Area at a time, in `docs/requirements/<area>.md`. The README in that folder holds the area table, with the source paths each Area owns, and the file format. A **Spec** is different: it is the plan for one change, and lives in `.scratch/` or your tracker. A Spec says what to change; Requirements say what is true.

One requirement:

```markdown
### req-aut-003: Lock after repeated failures

When a user fails sign-in 5 times within 15 minutes, the system shall lock the account for 30 minutes.

- Status: implemented
- Rationale: Slows password guessing without permanent lockouts that need support.
- Verification: test: tests/auth.test.ts "req-aut-003 locks after 5 failures"
- Source: docs/stories/login-hardening.md
- Legacy ID: AUTH-12
```

### Where user stories are kept

A Spec opens with user stories: who wants a behaviour, and why. When `/to-spec` writes a Spec, the installed `CLAUDE.md` rules also have Claude copy those stories, exactly as written, into `docs/stories/<slug>.md`, where `<slug>` is the name of the Spec's directory. The file's first line, `Spec: <path>`, points back to the Spec. The `docs/stories/` directory is tracked, and appears with the first stories file; `/conform` doesn't create it.

A stories file is written once and never maintained. It has no IDs and no status, and it is not a requirement: the Requirements stay the only record of what the system does, and a story never overrides one. A requirement written from a Spec names the stories file as its `Source:`, as in the example above. A bug fix with no Spec names its ticket instead, or writes `fix: <one-line description>` when it has none. A second source is appended to the same line after `; `.

A repo that doesn't keep `.scratch/` loses nothing: the trace goes through the stories file, so every `Source:` that names a doc stays readable: it names a file that is kept, or a legacy requirements doc pinned as `<path> @ <sha>`, which `git show <sha>:./<path>` reads, from the area file's Component folder, after `/conform` deletes the doc (if the folder has moved since `<sha>`, use its path at that commit). Only the stories file's `Spec:` line may dangle. Existing `Source:` entries are left as written; the convention applies to Specs written from now on.

### Status lifecycle

| Status | Set by |
|---|---|
| *proposed* | `/to-spec`, when it writes the Spec. The pass criterion is `TBD`. Also what `/conform` leaves a requirement at when its rationale is unknown. |
| *approved* | `/implement`, as the ticket's first criterion says (`Requirements first: req-aut-003 (add: proposed → approved)`). Bug fixes with no Spec write the requirement straight in as *approved*. |
| *implemented* | `/implement`, in the same commit that lands the code, with the pass criterion filled in. |
| *retired* | `/implement`, in the commit that removes the code and the tests carrying the requirement's ID. |

Whether a requirement is verified is never stored. It is found by checking its pass criterion.

How a requirement moves through those statuses, and what the drift check asks of a commit:

```mermaid
flowchart TD
    subgraph LIFE ["One requirement"]
        tospec["/to-spec"] --> proposed["proposed<br/>pass criterion TBD"]
        proposed -- "/implement, before any code" --> approved["approved"]
        nospec(["Work with no Spec"]) --> approved
        approved -- "commit that lands the code:<br/>pass criterion filled in" --> implemented["implemented"]
        implemented -- "behaviour changes:<br/>new statement, with the code" --> implemented
        implemented -- "commit that removes the code<br/>and its tests" --> retired["retired"]
    end

    tospec -. "copies user stories" .-> stories[("docs/stories/")]
    conform["/conform<br/>drafts from existing code"] -. "test covers it" .-> implemented
    conform -. "no test" .-> approved
    conform -. "reason unknown" .-> proposed

    subgraph COMMIT ["Every git commit by Claude that changes source"]
        check{{"drift check:<br/>needs one of these"}}
        check --> edit["A requirements area file<br/>in the commit"]
        check --> unchanged["Behaviour is the same:<br/>Requirements: unchanged — reason"]
        check --> restored["Fix matches an existing requirement:<br/>Requirements: restored — req-xxx-nnn"]
    end
```

### The rules live in `CLAUDE.md`

There is no requirements skill. `/conform` installs a section into your `CLAUDE.md` (between `stoops-skills:requirements` markers), and `/to-spec`, `/to-tickets` and `/implement` follow it because they read that file. So do the subagents `/implement-spec` starts, so what this section says of `/implement` holds for them too. The one exception is the review in [step 4](#the-flow-idea-to-ship): those subagents skip it, since `/implement-spec` reviews once, on the integration branch. `/conform` also adds a `## Requirements` section to `CODING_STANDARDS.md` for `/code-review`, asking first when you already have that file. Don't edit the marked text; `/conform` replaces it whole on every run.

### The drift check

The plugin ships a `PreToolUse` hook that checks each `git commit` Claude runs. A commit that stages a source file must also change a Requirements area file (any `docs/requirements/*.md` other than `README.md`), and, for source that an Area owns, that Area's file ([Areas own source paths](#areas-own-source-paths)). If observable behaviour doesn't change, the commit message can end with the trailer `Requirements: unchanged — <reason>` instead. A fix that brings the code back in line with an existing, unchanged requirement ends with `Requirements: restored — req-xxx-nnn` instead; the ID must head an active (not retired) requirement at `HEAD`, in the area file that the Area table gives for its code. Finishing a merge, it may instead be active in another parent of the merge, and must still be active in the staged files. A scaffold commit made before any idea (such as one from `npm init`) passes the same way, with that trailer; there is no separate exemption for scaffolds.

#### Areas own source paths

The Area table in `docs/requirements/README.md` has a `Paths` column: the source each Area owns, as comma-separated, gitignore-style patterns anchored at the repo root, such as `/src/auth/, /bin/export.sh`. `/conform` fills it with the paths you approve, on install or when it upgrades a table that has no such column. No source path should have two owners.

Each Area whose source a commit changes has to answer for itself, so an edit to the billing requirements no longer excuses a change to sign-in. Any of these answers for Area `aut`:

- a change to `aut`'s area file
- the trailer `Requirements: unchanged (aut) — <reason>`, one for each Area that didn't change
- the trailer `Requirements: unchanged — <reason>`, which names no Area and so covers them all
- the trailer `Requirements: restored — req-aut-nnn`, naming one of its requirements

The rest of the rules:

- Source that no Area claims is answered by any area file of its Component (a root one when it is in none), or by a trailer (one that names an Area or a requirement counts only when that Area is in the same folder), so scaffolding and ordinary new files aren't blocked. `/code-review` flags new source files that no Area claims.
- Exempt files stay exempt, whatever Area's paths match them.
- A file that `HEAD` already has is judged by the table as committed in `HEAD`, so a commit can't remap files to get past the check. Only a path `HEAD` doesn't have is judged by the staged table, so a new path and its table row land together. An amend uses `HEAD`'s parent.
- A table with no `Paths` column, or an Area with an empty cell, claims nothing: any area file answers for that source.
- Finishing a merge, the same rules apply to what the resolution wrote.
- A new Area's paths are added by the commit that first lands its code.

Moving or removing code can't leave the table stale. Two commits are denied until the table is updated in that same commit, and no trailer overrides either:

- one that removes the last file an Area path matches (a path that already matched nothing is left alone);
- one that renames a file from a path an Area owns to a path no Area claims. A move to another Area's path, or to an exempt path, passes this.

A rename is what `git diff -M` reports, so a file that is moved and heavily rewritten in one commit can slip past the second.

The drift check is a reminder, not a gate: it catches an ordinary commit that forgets the Requirements, not a command written to get past it. `/code-review` is the backstop. These are its limits:

- A commit run through a wrapper such as `bash -c`, `env` or `timeout`, a heredoc fed to a shell, or a git alias isn't checked.
- A `-F` message file written by the same command as the commit isn't there yet when the hook reads the command.
- A deleted or whitespace-only area file still answers for a source change.
- A quoted "shall" still counts in the check for more than one "shall".

What it does check:

- Files that can't change behaviour are exempt, so a commit of only these passes:
  - tests: `test/`, `tests/`, `__tests__/`, `*.test.*`, `*.spec.*`, `*_test.*`, `test_*.*`
  - lockfiles: `*.lock`, `package-lock.json`, `pnpm-lock.yaml`, `uv.lock`, `Cargo.lock`, `go.sum`
  - docs: `*.md`, the root's `docs/**` and each Component's `docs/**` (a subfolder with its own `docs/requirements/README.md`), and `.scratch/` at any depth
  - repo plumbing: `.gitignore`, `.gitattributes`, `.editorconfig`, `.github/**`, `.claude/**`, `LICENSE*`

  Manifests such as `package.json` and `pyproject.toml` are still checked.
- To exempt more files, such as generated code or vendored libraries, list them in `docs/requirements/.drift-ignore`. It uses gitignore syntax, so a `!pattern` can't re-include a file under an excluded directory (write `vendor/*`, not `vendor/`, if you need exceptions). Its patterns add to the defaults and can't replace them: a `!pattern` there re-includes only files that the same file exempted. The hook reads the file as committed in `HEAD`, so a commit can't exempt its own files: commit a change to `.drift-ignore` before the files it exempts. The trace check also leaves the files it matches out of its Requirement ID scan, test files included, so a fixture can hold a made-up ID once listed there; a file a Verification names is still scanned.
- Patterns match case-sensitively on every OS, so `Docs/` is not `docs/`.
- A renamed or moved file is checked under both its old and new path, so moving a source file to an exempt path still counts.
- A shell command with no `commit` in it is let through at once. A command that spells the word in pieces, such as `git com''mit`, isn't checked.
- A commit that stages an area file is denied when a requirement it adds, or whose Statement it changes, has more than one "shall" (counted by `lib/req-check.sh` on the staged file). The message names the file and ID; split the requirement. A requirement is matched by its ID across all area files at `HEAD`, so moving one between files, or editing only its attributes, doesn't count as a change, and old two-"shall" requirements don't block unrelated edits.
- A commit that stages an area file, `docs/requirements/README.md`, a test file (by the test patterns above) or a file a Verification names is denied when it adds a broken trace: a `test:` Verification whose file or test name no longer resolves, a test citing an undefined or retired Requirement ID, or an `implemented` requirement with no test (found by `lib/trace-check.sh` on the staged files and on `HEAD`). Only traces broken in the staged files but not at `HEAD` count, so old breakage doesn't block unrelated work. It is also denied when it lists a new test in a Verification and the test's name has no live Requirement ID, written `req-xxx-nnn` or `req_xxx_nnn` in any case (any live ID counts). A test is new when no test file at `HEAD` holds its name, so renaming an ID-less test counts, while moving or splitting test files, or listing an existing test, doesn't. The commit that installs the workflow is exempt, and a run of the script on the working tree doesn't report this. The message lists each one; fix it in the same commit, since no trailer overrides it. The trace check also reads source files: a Citation (a `req-xxx-nnn` in a comment) that names an undefined or retired requirement is reported when the script is run directly, and by `/conform`, but a commit that stages only source files isn't checked by the hook. Source files exclude test files, anything under `docs/` or `.scratch/`, Markdown files (`*.md`), files `.drift-ignore` matches and binary files. Test files that `.drift-ignore` matches aren't scanned either, unless a Verification names them. `.drift-ignore` is read from `HEAD` when the hook asks (from the staged files while `HEAD` has no requirements README, so the commit that installs the workflow applies its own), and from the working tree when the script is run directly. The hook's trace check reads the staged files and `HEAD` from git's objects, with no checkout.
- The check is active only in repos that have `docs/requirements/README.md`. Elsewhere it does nothing.
- A commit is checked in the repo it goes to: the hook follows `cd`, `pushd`, `Set-Location` and `git -C` when the path is literal. When it can't work the directory out (`git -C "$PWD"`, `$(pwd)`, `$env:X`, `~`, or a `cd` that may not run, such as one inside an `if`), it denies the commit if the session's directory is in a repo that has the check, and says to use a literal path. Otherwise it stays silent.
- Only `git commit` is checked. `merge` (including `merge --continue`), `rebase`, `cherry-pick` and `revert` pass.
- The message has to be in the command or in a file or commit it names: `-m`, `-F`, `-C` or `--no-edit`. With `-F -`, it is read from a heredoc on the commit (`git commit -F - <<'EOF'`). Piped input, `<<<` and `< file` are denied, as is an unquoted heredoc that the shell would expand.
- A `git commit` that finishes a merge, after a conflict or `git merge --no-commit`, is checked only for what the resolution wrote. A file that matches the other branch, or git's own clean automatic merge, passes. Source that you resolved by hand, edited, added or deleted, or put back to your version over the other branch's change, needs an area file that the resolution also changed, or a trailer. A "shall" or trace finding that any parent already has doesn't count. The message still has to be up front, so use `git commit --no-edit`, or `-m` with the trailer. Where git can't compute the automatic merge (an octopus merge, unrelated histories, a git older than 2.38, which lacks `merge-tree --write-tree`), the source and area files get the ordinary check against `HEAD`. Any other error while computing it blocks the commit. The hook computes that merge without your Git config or custom merge drivers, and reads attributes only as committed in `HEAD` (git 2.41 or later; older versions read none), so a built-in driver such as `merge=union` counts when `HEAD`'s `.gitattributes` names it. A file that only your config, a custom driver, other attributes or a strategy option (`-X ours`, `-X theirs`, which git doesn't record) would merge that way needs a trailer or an area file.
- Only Claude's commits are checked. The hook is a Claude Code hook, not a git hook, so your own commits are never touched.
- It needs **Claude Code v2.1.295 or later**, for `onFailure: "block"`. With that setting, a hook that crashes or times out blocks the commit instead of letting it through.
- It runs in bash using the perl that ships with Git Bash. It doesn't need node, python or jq.

### What `/code-review` checks

The `## Requirements` section of `CODING_STANDARDS.md` tells `/code-review` to:

- read every commit message in the range, and read the diff of each commit with a `Requirements: unchanged` or `Requirements: restored` trailer, flagging it if the diff changes described behaviour or adds behaviour no requirement covers;
- check that each behaviour-changing commit added, changed or retired the matching requirement, in the right area file;
- flag status problems: code landing for a *proposed* requirement, code landing for a requirement still *approved* at the end of the range, an *implemented* `test` requirement whose test doesn't exist, a test added in the range without its requirement's ID in its name, and an *implemented* requirement whose pass criterion is still `TBD`;
- flag requirement quality in each touched area file: no "shall", several behaviours in one statement, missing or restated rationale, contradictions, duplicates and unspecified failure behaviour;
- flag a `Source:` in a touched area file that names a missing path, or a `<path> @ <sha>` that `git show` can't read;
- flag a source file added in the range that no Area's paths claim, when the Area table gives any.

## Conforming an existing repo

1. **Run `/setup-matt-pocock-skills`.** You start it; Claude can't. `/conform` stops with that instruction if Matt's setup hasn't run.
2. **Run `/conform` and approve the Areas.** It proposes Areas, `.drift-ignore` patterns, Legacy ID patterns and the repo's legacy requirements docs (older docs, such as those under `docs/specs/`, that the Requirements will replace), and you edit them until you approve. It then installs the conventions in one commit, recording each Area's paths in the Area table, which switches the drift check on. Until you review an Area, the drift check ignores its files.
3. **Review each Area.** `/conform` drafts that Area's requirements from the code, fixes any broken trace the trace check finds in the draft (such as a mistyped test name in a Verification), shows them with the conflicts, stale docs, suspected bugs and tests that don't assert their behaviour that it found, and commits them once you approve. One Area per commit; you can stop and carry on in a later session.
4. **Re-run `/conform`** to resume the next pending Area, or to upgrade the installed conventions when the plugin's format version has moved on. If nothing has changed it says so and does nothing.
5. **Retire the legacy requirements docs.** Once every Area is reviewed, `/conform` offers this step: right after the last Area's commit, and again on each later re-run until you finish or decline it. It shows which requirements each doc section maps to, lists the sections they don't fully state (a shared Legacy ID isn't enough), asks you per section for an ADR, a *proposed* requirement or discard, and commits what you keep. When there are follow-ups (the new requirements, content that fits no Area, the remaining open items), it files them in one `needs-triage` ticket. It then shows the files it would delete and waits for an explicit yes; nothing is deleted without it. The delete commit removes the docs and `.scratch/conform/progress.md` and fixes links to the docs; Legacy IDs such as `AUTH-12` stay as written. If tickets must land first, add `Blocked by: NN, NN` (tickets in `.scratch/conform/issues/`) under the section's `State:` line in `progress.md`: the step isn't offered until they are `resolved` or `wontfix`, though you can still ask for it. You can decline: the docs are kept, `/conform` stops offering, and you can still ask for the step later.

A repo with no source (nothing tracked outside the drift check's exempt patterns) has nothing to propose: `/conform` skips steps 2 and 3 and just installs the conventions in one commit, with an empty Area table. `/to-spec` proposes the first Area when your first idea reaches it.

Along the way:

- **Code wins.** A requirement states what the code does now. Where docs or tests disagree, the requirement follows the code.
- **Conflicts become issues.** Suspected bugs are filed as `needs-triage` issues, and each Area's untested requirements go into one verification-gaps issue.
- **A test's name isn't coverage.** `/conform` reads each candidate test's body and counts it only when it asserts the behaviour.
- **Existing tests keep their names.** `/conform` never renames a test or adds an ID to one; it records the test's name as it is.
- **Old IDs become Legacy IDs.** Tokens such as `AUTH-12` that you confirm as requirement IDs are carried on the matching requirement as `Legacy ID`.
- **Doc sources are pinned to a commit.** A requirement drawn from a doc names it as `Source: <path> @ <sha>`, the commit the doc was read at, so its origin stays readable after the doc is deleted. Upgrading a repo conformed at an older format pins its existing bare doc paths the same way.

### Monorepos

A **Component** is a subfolder of the repo with its own `.scratch/` or its own `docs/requirements/`. The root is not a Component. Components may nest, and a file or ticket belongs to the nearest one above it. No list of them is kept: they are found from the repo's files, and ignored folders, installed dependencies, nested repos and worktrees hold none. A repo with no Components works as described everywhere else in this README.

A monorepo has **one install**: one format version, one drift check and one trace check, and Area codes and Requirement IDs are unique across the whole repo.

- **Each Component keeps its own** Requirements, ADRs, tickets and stories files. The root keeps what no single Component owns: behaviour two or more carry out jointly, and the code outside every Component. A Feature confined to one Component keeps its Spec, tickets and stories there; one that touches more than one keeps them at the root.
- **Only the root `docs/requirements/README.md` holds the format.** A Component's README holds its Area table, and it has its own `.drift-ignore`. Every path in a Component's table, area files and `.drift-ignore` is relative to the Component. Ownership goes by the nearest Component that has such a README; one that has only a `.scratch/` belongs to the folder above it.

What `/conform` does with them:

- **First run.** It proposes Components from workspace manifests, subfolder manifests and `.scratch/` folders, and you edit the list before anything is written. It then proposes Areas within each Component and at the root, and installs them all in one commit, with one progress file at the root.
- **Later steps.** Drafting an Area writes its file in its Component and files its issues in that Component's `.scratch/conform/`. The ADR pass numbers each Component's ADRs on its own. Retiring legacy requirements docs covers every Component.
- **Re-runs.** It offers each Component that isn't conformed yet, and offers to move each Area whose code is in one into it, keeping every Requirement ID. This is how a repo conformed at the root alone moves into Components. An Area that spans two is shown for you to split or leave at the root. You can decline, and the install stays as it is.

## The ticket board

`/ticket-board` shows where the work stands: every feature's open tickets under `.scratch/`, grouped by feature and ordered by number. Each line gives the ticket's status, its type when it has one, whether it is free or blocked (and by which open tickets), and which ticket is the frontier, the one to work next. It only reads the ticket files; it changes none of them. To choose a skill rather than a ticket, ask `/ask-matt`. For example, `/ticket-board login-hardening` might print:

```
Tickets: 3 open, 2 closed

login-hardening
  03  Lock after repeated failures  [ready-for-agent] [free] [frontier]
  04  Unlock by email               [ready-for-agent] [blocked by 03]
  05  Audit lockouts                [needs-triage] [free]
```

- By default only open tickets are shown: anything not `resolved` or `wontfix`.
- In a [monorepo](#monorepos) it covers every Component's `.scratch/` with nothing to configure, from whichever folder you run it in. A Component's feature is shown as `<component>/<feature>`, such as `apps/web/login`, and a root feature by its bare name; the list is grouped by Component, root first. A `.scratch/` in an ignored folder, an installed dependency, a nested repo or a worktree isn't read (the root's own always is).
- A ticket waits on the tickets its `Blocked by:` line lists, separated by commas: a number for a ticket of the same feature, or a ticket file's path from the repo root, such as `apps/web/.scratch/login/issues/02-lock.md`, for one elsewhere. Text in parentheses is ignored. The board shows a blocker elsewhere as `apps/web/login 02`. An entry that names no ticket is marked `(broken)` and keeps its ticket blocked.
- `--all` adds the resolved and wontfix tickets to the terminal board. It changes nothing in the page, which always has them.
- A feature name, such as `/ticket-board ticket-board`, shows only that feature; in a monorepo, a bare name shows that feature in every Component that has one, `<component>/<feature>` shows one, and a Component's path, such as `/ticket-board apps/web`, shows all its features. An unknown name lists what there is. With `--html` the page still holds every feature, and starts on the named feature's page.
- `--html` also writes the board as a self-contained HTML page at `.scratch/.status/index.html` (gitignored), prints its path and opens it in your browser. From then on the page [follows the tickets](#the-page-follows-the-tickets).
- `--no-open`, with `--html`, writes the page without opening it.

### The page

The page works offline and makes no network request. It says when it was generated and how old that is. It holds the full text of every ticket, Spec and map, so anyone you send the file to can read all of them.

- **The board** lists tickets grouped by feature, each with its status, its type, whether it is blocked and how many of its criteria are ticked, under a status bar per feature. A sidebar counts the open and closed tickets and how many features each are spread over, and lists the features that have tickets, each with its open count and how much of it is closed. A feature without tickets (only a Spec or map) is in neither the sidebar nor the feature filter. "Hide completed features", on until you untick it, leaves the features with nothing open out of the sidebar only. Closed tickets are hidden until you tick their statuses.
- **Components.** In a monorepo, the sidebar, the list and the Feature filter group features under their Component, root features first, and the filter ticks or unticks a Component as a whole (a Component nested inside it is ticked on its own). Search matches a Component's name, and the address names a wholly ticked Component, so features it gains later show too.
- **Up next** gives each feature's frontier ticket and copies the command that starts it.
- **Flags** mark a ticket with an unrecognised status or a missing one (except in a feature with a map), one that waits on a ticket that doesn't exist, and a resolved one with unticked criteria.
- **Filters and search.** Tick any combination of features, statuses, types and blocked or free, sort by number, title, status or progress, and search the full text of tickets, Specs and maps. The page's address keeps them, so reload, Back and bookmarks do too. A feature's page has the same filters, search and sort, shared with the board, all but the Feature filter.
- **Ticket and feature pages.** Click a ticket to read it, with links to its blockers, the tickets it blocks and its neighbours. A feature's page lists its tickets, open ones first, and shows its Spec and map, which the filters leave whole. Both give the full path, to copy or to open in VS Code.
- **Specs and maps.** A sidebar link under "All tickets" opens one list of every feature with a Spec or a map, completed features and ones without tickets included, with its ticket counts or note and a link to each document.
- **Keyboard and looks.** `/` reaches search, `j` and `k` move between tickets and Enter opens one. The page follows your system's light or dark setting, with a switch of its own.

### The page follows the tickets

Once a repo has a page, you don't need to run the command again. When Claude or a subagent adds, changes, renames or deletes a ticket, Spec or map, the page is rewritten, and an open tab reloads itself a few seconds later, also in the middle of a turn. You stay where you were: the same page, scroll position, filters, search, sort, collapsed features and focus. The tab waits while you type in search or have a dropdown open.

- **What updates it.** The plugin ships a second hook, besides the drift check. It runs in the background after each of Claude's file edits and shell commands that succeeds, when you send a prompt and when Claude finishes a turn (so what a failed command changed shows at the next of those two), and rewrites the page only when something under a `.scratch/` has changed, the root's or a Component's, however deep. It never blocks anything: Claude doesn't wait for it, and it prints nothing.
- **Your own edits**, and those a `git pull` or a branch switch brings in, show the next time you send a prompt or Claude acts in that repo.
- **Only while Claude Code is in use in the repo.** With no session there nothing rewrites the page, so go by its age, or run `/ticket-board --html` again. `claude -p` stops background hooks when it exits, so the last change of such a run may show only at the next one.
- **To turn it off**, delete `.scratch/.status/index.html`. In a repo without that file the hook writes nothing. Each worktree has its own page.
- **"Last update failed"** beside the page's age means the last background rewrite failed, or hung and was stopped. You are reading the last page that was written. The next check tries again, and the notice goes after a write succeeds. If it stays, run `/ticket-board --html` to see the error.
- **A tab opened before the plugin was updated** to a version with this hook needs one reload by hand.

## Matt's other skills

These aren't in the diagram. Each is documented in [Matt's repo](https://github.com/mattpocock/skills).

- `/ask-matt`: asks which skill or flow fits your situation.
- `/prototype`: builds a throwaway prototype to answer a design question.
- `/tdd`: test-driven development, red-green-refactor.
- `/research`: investigates a question against primary sources and saves the findings.
- `/domain-modeling`: builds and sharpens `GLOSSARY.md` and ADRs.
- `/codebase-design`: shared vocabulary for designing deep modules.
- `/improve-codebase-architecture`: scans a codebase for deepening opportunities and reports them.
- `/grilling`, `/grill-me`: relentless interviews that sharpen a plan or design.
- `/handoff`: compacts the conversation into a handoff document for another agent.
- `/teach`: teaches you a new skill or concept within the workspace.
- `/wizard`: a guided script for steps only a human can do.
- `/writing-for-agents`: how to write skills and `CLAUDE.md`.

