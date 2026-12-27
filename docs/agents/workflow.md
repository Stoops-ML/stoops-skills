# Working in this repo

## Tests

Full suite: `bash tests/all.sh`, with `run_in_background`. It runs every `tests/*.test.sh` side by side, each into its own output file, prints a progress line as each suite ends, then a summary in alphabetical order with each suite's result, time and last line, the total time, and each failing suite's FAIL lines. It exits non-zero when any suite fails. `bash tests/all.sh --serial` runs one suite at a time: use it to measure a suite's own time, since side by side the suites slow each other down.

While working a ticket, `bash tests/all.sh --since <base>` runs only the suites that cover the files changed since `<base>`: committed, uncommitted, and untracked files that aren't ignored. It combines with `--serial`, and prints the suites it selected and why the rest were skipped. A ref git can't resolve is an error, and no suite runs.

- **Coverage header.** Each suite names what it covers in a `# Covers:` line in its leading comments: git pathspec globs relative to the repo root, space-separated (`*` also matches `/`; a directory covers everything under it). Include the scripts the tested script runs or sources, such as `lib/tickets.sh`. The word `always` among the patterns marks a suite that runs on every selective run: the fast `req-check` and `syntax-check`. A new suite needs a header; `tests/syntax-check.test.sh` checks that every suite has one and that each pattern matches a tracked file.
- **Selection**, for each changed file: a file on the ignore list (`.scratch/`, `docs/`, `GLOSSARY.md`, `CODING_STANDARDS.md`, `CLAUDE.md`, `.claude-plugin/plugin.json`, `tests/page-check.*`, kept in `tests/all.sh`) selects nothing; a change to the runner selects every suite; otherwise the file selects each suite whose header matches it, and a suite's own file selects that suite. A file no header matches selects every suite, and the runner names it: add it to the right header if a suite does cover it.
- **Stale header.** Before a selective run, a pattern that matches no tracked file (a renamed or deleted script) stops the runner with an error naming the suite and the pattern. A full run doesn't read the headers.

Budgets, kept in `tests/all.sh`: 300 seconds for a full run, 120 seconds for a selective run (`--since`); a `--since` run that skips no suite is a full run, held to the full budget. A run over its budget prints a `WARNING:` line after the summary and keeps its exit code; a wall-clock time is too noisy on a laptop to fail a run. `ALL_BUDGET_FULL` and `ALL_BUDGET_SELECTIVE` override them, for tests.

Times on the Windows laptop. A full run took 527 s side by side on 2026-12-25, over its budget, so the warning fires; `drift-check.test.sh` is the slowest suite and sets the total. Each suite's own time, run on its own, is in its line below (measured on 2026-12-13 unless the line gives another date).

- `tests/drift-check.test.sh`: the drift check hook, at one seam. Slow (423 s on its own for 421 cases on 2026-12-25): run the bare command with `run_in_background` and wait for the completion notice, or filter by case name (`bash tests/drift-check.test.sh smoke:`). Cases start from shared fixtures (`seed`, `adopted`, `restored`, `traced`, `owned`), built once per run and copied per case, and run in parallel, one worker per CPU, printed in case order once all are done. `SERIAL=1` runs them one at a time and prints as it goes, for debugging a case.
- `tests/templates.test.sh`: the installed templates and the `/conform` skill's links to them. Fast (13 s).
- `tests/hook-try.test.sh`: `hook-try.sh`, including a non-ASCII (em dash) trailer. Fast (14 s).
- `tests/ticket-board.test.sh`: the board script (`skills/ticket-board/board.sh`) at its command line, including the data `--html` embeds in the page and when it opens the page. About 60 s on Windows run on its own with `bash tests/ticket-board.test.sh`, measured on 2026-12-24, not from the `--serial` run: run it with `run_in_background`. Filter by section while working on one part (`bash tests/ticket-board.test.sh blocked`, or `html` for the page). Each repo starts as a copy of one fixture, an empty git repo built once per run. Each case copies the repo as it stands into its own directory and runs its check there as a background job, one per CPU at most, while the next states are built. The results are printed in case order once all are done. `SERIAL=1` runs each case in the foreground and prints as it goes. Most of the time is the board script itself, run once per case; on Windows more than about 4 jobs at once gains nothing. Its `readme` section checks the sample board in the README's `## The ticket board` against a real run, padding included, so a change to that sample or to the board's format runs it.
- `tests/board-refresh.test.sh`: the hook that rewrites the Ticket board's page when the tickets have changed (`hooks/board-refresh.sh`). Each case writes a page in its own scratch repo, makes a change, feeds the hook an event's JSON on stdin and reads the page's data. It runs the command `hooks/hooks.json` registers for that event and tool, so an event that isn't registered as a background hook fails too. Its `overlap:` cases run several hooks at once, from a copy of the plugin whose board script is a stand-in that logs when it starts and ends, and can wait, hang or fail. `BOARD_REFRESH_GIVE_UP=<seconds>` shortens the 60 seconds the hook allows a rewrite. About 80 s on Windows on its own, measured on 2026-12-25: run it with `run_in_background`. Filter by case-name prefix (`bash tests/board-refresh.test.sh off:`); `SERIAL=1` runs one case at a time and prints as it goes.
- `tests/ticket-perf.test.sh`: the process-count guard for `board.sh` and `hooks/board-refresh.sh` (with no page, nothing changed, and a rewrite). It runs them on 25 and 50 tickets with `PATH` set to a shim that logs each command start, and checks the count stays within a fixed bound, so a process start per ticket fails it. Subshells don't show up there; check for them in review. A command they start that the shim lacks fails the same-output check: add it to `CMDS`. About 15 s on Windows; it passes side by side with the other suites, since its counts, not its times, are checked.
- `tests/req-check.test.sh`: the requirements check (`lib/req-check.sh`) at its command line: area-file paths in, findings, stderr and exit code out, plus its `--statements` and `--attributes` modes. Fast (5 s).
- `tests/trace-check.test.sh`: the trace check (`lib/trace-check.sh`) at its command line, run from the root of a throwaway repo per case: findings, stderr and exit code out, in the working tree and on git trees. About 80 s on Windows on its own, measured on 2026-12-25.
- `tests/runner.test.sh`: the test runner (`tests/all.sh`) at its command line. Each case copies the runner into a throwaway repo next to stub suites, which record that they ran and what else was running, so side by side and one at a time are checked by overlap, not by wall-clock time. About 60 s on its own on Windows (26 s before its `--since` cases), and much slower beside the other suites. Its `since:` and `stale header:` cases give each stub its own `# Covers:` header and change files in the repo before running `--since`. About 26 s on Windows.
- `tests/syntax-check.test.sh`: which scripts the pre-commit hook's syntax check covers (every `*.sh` git sees, tracked or untracked, not ignored), and that every suite's `# Covers:` patterns match tracked files. Fast (8 s).
- A pre-commit hook (`.claude/hooks/syntax-check.sh`) runs the shell syntax check, refuses a `for` loop over `$(ls …)` or `$(find …)` in `skills/` and `lib/` scripts, and runs the `smoke:` cases before every commit Claude makes.

## Browser check for the page

`bash tests/page-check.sh` builds scratch repos, writes the Ticket board page with `board.sh`, and drives it in a headless Chrome (`tests/page-check.py`, run by `uv` with Playwright). It names each failed case and exits 1; it exits 2, naming what is missing, when it can't run (no `uv`, no Google Chrome). Arguments pick groups of cases: `list`, `filter`, `sort`, `address` (reload, Back, unknown values), `fixed` (what the filters leave alone), `closed` (nothing open, no tickets), `theme`, `search`, `keyboard` (`/`, `j`, `k`, Enter and what Tab reaches), `ticket` (ticket pages, their links and markdown), `feature` (Feature pages, their tabs, outline, links, paths and the start Feature), `path` (paths and copying), `back` (Back from a ticket), `upnext` (the Up next strip and the frontier ticket's command), `progress` (criteria counts and sorting by them), `flags` (problem flags), `age` (how old the page says it is, and the refresh command), `live` (an open tab reloading itself when the page is rewritten, the version file it reads, what a reload keeps and what it waits for, and the notice that an update failed, which it brings about with the refresh hook and a board script that fails; about 2 minutes, since it waits for the page to look), `repo` (every ticket in this repo), `clean` (no script errors, no network requests), `narrow` (no part scrolls sideways at 400 px) and `speed`, which on a repo of 500 tickets fails when the board takes over 300 ms to load or to reload halfway down, or applying a filter, the first search, the first ticket opened or a later one takes 50 ms or more, each the median of five runs, and prints the times (`bash tests/page-check.sh speed`; run it on an otherwise idle machine, since a busy one can fail it). About 3 minutes on the Windows laptop, measured on 2026-12-24.

Neither `bash tests/all.sh` nor the commit hook runs it. Run it by hand whenever the page or the data `board.sh` puts in it changes, and record the result on the ticket. To try the check itself, `PAGE_CHECK_BOARD=<path to a broken copy's board.sh>` and `PAGE_CHECK_CHROME=<path>` replace the board script and the Chrome it drives; a copy needs `skills/ticket-board/` and `lib/`.

## Trial of the live page

The refresh hook's suite and the browser check's `live` group run the hook's command and the page, not Claude Code. Repeat this trial after a change to how the hook is registered. It needs the user's approval for the nested session.

1. Make a scratch repo outside this one with three open tickets under `.scratch/<feature>/issues/`, commit them, and write its page with this branch's board script: `bash <checkout>/skills/ticket-board/board.sh --html`. Keep the page open. For the timing, copy this repo's `.scratch/` in too: with only three tickets a write takes under a second.
2. Start `claude --setting-sources project --plugin-dir <checkout> --plugin-dir <mattpocock-skills> --debug-file <log>` in the scratch repo. The debug log's `moved to the background` lines name `board-refresh.sh` under `stoops-skills@inline`, which shows the hook is this checkout's and not the installed plugin's.
3. Check each, watching the tab and the terminal:
   - ask Claude to change a ticket's status and then run `sleep 20`: the tab shows the status before the turn ends;
   - ask for the same from a subagent: the tab shows it while the subagent is still going;
   - edit a ticket by hand while Claude is idle: the tab keeps the old text until the next prompt, then shows the edit;
   - neither turn waits for a rewrite, and the hook leaves no line in the terminal. The spinner flashes `running PostToolUse hook` for a few hundredths of a second as each run starts, so make this check with no other hooks configured (`--setting-sources project` in the scratch repo);
   - ask for six title changes, one at a time with `sleep 8` after each: note the time from each write to the tab showing it (3 to 5 s on the Windows laptop);
   - delete `.scratch/.status/index.html`, then ask for a status change: the file doesn't come back.

## Trials

Skills are prompts, so they are tried in a scratch repo, not unit-tested. This section covers `/conform`; the conventions trial is below it.

A skill added or changed on the current branch is not in the session's skill list (the installed plugin is an older copy), so its trial follows its `SKILL.md` by hand from the repo root; say so in the ticket's trial notes.

1. `bash tests/conform-trial-setup.sh <new-directory>` builds the scratch repo (`--no-setup` leaves out Matt's setup; `--installed` starts from a partly conformed repo at format v1, built from the frozen copies in `tests/fixtures/`, for re-runs).
2. Run the skill there. A nested `claude -p` run needs the user's approval, and the permission classifier refuses it in auto mode; the fallback is to follow `skills/conform/SKILL.md` by hand in the scratch repo, stating that in the ticket.
3. `bash tests/conform-trial-check.sh <repo> <code> <area-file> <reviewed-source> <pending-source>` checks the mechanical facts. Comparing the requirements and their statuses against the spec stays manual. For `aut` it also checks that only the fixture's asserting test is on a Verification and that the three that assert nothing about their behaviour are in an issue.
   For the no-source path, `bash tests/conform-trial-setup.sh <new-directory> --empty` builds a repo with Matt's setup and no source, and `bash tests/conform-trial-check.sh <repo> --empty` checks the install's mechanical facts (listed in its header); run it before the second case, since added source makes the tree dirty. Then add one source file with an approved Area and try commits with `tests/hook-try.sh`: source alone is denied, a requirements change or the `Requirements: unchanged — <reason>` trailer is allowed.
   For the ADR pass, add `--adrs` to the setup (`conform-trial-setup.sh <dir> --adrs` for a first run, `<dir> --installed --adrs` for a re-run from an older format): it adds `docs/adr/` with a numbered, a numberless (linked from `docs/notes.md`), an untitled and a duplicate-numbered ADR. After `/conform`, `bash tests/conform-trial-check.sh <repo> --adrs <install-commit>`; for a repo built without `--adrs`, `--adrs-absent` checks that no directory or commit appeared.
   For legacy requirements docs, add `--legacy` to the setup (with or without `--installed` and `--adrs`; not with `--empty`): it adds `docs/specs/authentication.md` with AUTH Legacy IDs and one section no code covers (AUTH-14), linked from `docs/notes.md`, and from an ADR with `--adrs`; without `--adrs` there is no `docs/adr/`. After the install, `bash tests/conform-trial-check.sh <repo> --legacy` checks that `progress.md` lists it under `## Legacy requirements docs` with `State: pending`. With `--installed`, it also commits `aut`'s area file with two bare `Source:` entries to that doc, added in different commits (plus an already pinned one, a `conform (derived from code)` one, a Spec path and a stories file); after the upgrade re-run, the `upgrade` case of `conform-rerun-check.sh` checks that only the bare ones were pinned, each to the commit that added its own line, in the upgrade commit.
   For the retire step (step 9), build with `--reviewed --legacy` (add `--adrs` if wanted): every Area reviewed at the plugin's current format, `progress.md` committed with the fixture doc `pending` and three open items (one names the fixture doc). Note `HEAD` before each run. `req-aut-002` there states only part of the AUTH-13 section; answer AUTH-12 (the code locks at 3, not 5) `discard`, and AUTH-13 and AUTH-14 `requirement (aut)` or `ADR`. After a decline, `conform-rerun-check.sh <repo> <before> kept`; after an accept, `<repo> <before> retire` checks the coverage pass (AUTH-14 and the partly stated AUTH-13 each kept as an ADR or a `proposed` requirement with a pinned `Source:`, in one commit before the delete; an ADR on a repo built without `--adrs` creates `docs/adr/` at `0001`), the delete commit (exactly the listed docs and `progress.md`, nothing added, each changed file a link fix, Legacy IDs kept, trailer rule) and the follow-ups ticket (the open items carried, each listed doc path in them pinned as `` `<path> @ <sha>` `` that `git show` reads, none left bare). The ADR pass of the same re-run may commit first (with `--adrs`); the check allows for it. The trailer rule for a non-exempt doc is in `tests/hook-try.test.sh`.
   For an existing `CODING_STANDARDS.md`, add `--standards` to the setup (first run, or with `--installed` for the upgrade): the file has its own rules and no `## Requirements` section. Note `HEAD`, run the skill, then `bash tests/conform-trial-check.sh <repo> --standards <before> yes` (or `no`, after declining). Try both answers, each in its own repo. After a no, draft an Area: its Check uses the plugin's copy of the review text, which no script sees.
4. For re-runs, `bash tests/conform-rerun-check.sh <repo> <before-commit> <same|upgrade|adrs|kept|retire|resume>` checks the mechanical facts of each case.

## Conventions trial

Matt's `/to-spec`, `/to-tickets` and `/implement` can only be started by the user, so the fallback is to follow his `SKILL.md` files by hand in a scratch repo and say so in the ticket. `/code-review` can be followed as written.

1. Build a conformed scratch repo: `conform-trial-setup.sh <dir> --installed`, then write the `aut` area file by hand.
2. Check each commit against the drift check before making it: `git add`, then `bash tests/hook-try.sh <repo> 'git commit -m "…"'` prints `allow` or the deny reason.
3. Seed the review: `bash tests/conventions-trial-seed.sh <repo>` makes a branch `seeded` (it refuses if `seeded` already exists). Its first two commits are the review's base: they install this checkout's conventions text and add what a conformed repo already has. The commits after them hold the faults and the cases that are not findings, both listed in the script's header. It prints the range `<base>..seeded`: review that, and expect every fault to be raised and none of the OK cases. The reviewers must not read the script.
4. Run it as `/mattpocock-skills:code-review` (the plain `/code-review` is a different skill), from inside the repo on `seeded`, spelling the range out; a bare `<base>` has been read as "review the base commit":

   ```
   /mattpocock-skills:code-review <base>

   Review the changes since <base> as the fixed point: everything in <base>..HEAD. Do not review <base> itself. Use `git diff <base>...HEAD` and `git log <base>..HEAD`. Run the Standards and Spec reviews as parallel sub-agents and report both axes separately.
   ```

The trial repos are sibling directories, `../stoops-trial-NN` next to this repo, named for the ticket that built them; the seed expects `stoops-trial-08` (its requirements cite `.scratch/lockout-reset/spec.md`, which a bare scratch repo lacks). Nothing deletes them; remove one by hand once its ticket is resolved.

## Writing tickets

Before a spec or ticket calls an attribute or term new, grep `templates/requirements-readme.md` and `GLOSSARY.md` for it. A name that already exists there is an extension of it, and the spec says how.

For each trial criterion, say which script checks it, or mark it manual; a criterion with no mechanical form (such as "a re-run changes nothing") invites a weaker stand-in. In a docs-only ticket the README structure check is `bash tests/templates.test.sh`; mark prose and diagram criteria (such as "the flowchart still renders") manual.

A refactor or extraction ticket whose regression check is an existing test also names at least one input that test doesn't cover (an unexpected file, an empty directory, a malformed line) and checks it, so "the old test still passes" isn't the whole check.

Commit a glossary or doc edit that a ticket relies on before the ticket is worked, and in its own commit when the file also holds unrelated changes. A criterion such as "no term the glossary doesn't define" names the terms it covers, so each one can be checked against the committed glossary.

Tick a criterion that depends on a trial only after the trial ran; if it was not run, leave the box open and say so in the trial notes.

Name a skill in an acceptance criterion by its name ("the `conform` skill has…"), not by `SKILL.md`. Where its text goes (inline, or a sibling file behind a pointer) is the implementer's call under `CODING_STANDARDS.md`.

## `/implement` then review

`/implement` asks for a review before the commit, but `/code-review` needs a fixed point and an uncommitted diff against `HEAD` is empty. So:

1. Note the base before starting: `git rev-parse HEAD`.
2. Implement, running `bash tests/all.sh --since <base>` (with `run_in_background`) after each change, and the full run, `bash tests/all.sh`, once before step 3.
3. Tick the ticket's criteria and add its trial notes (saying so when a trial was followed by hand, and giving the `drift-check.test.sh` pass count when it was run), then commit the work.
4. Review with the base as the fixed point: `/mattpocock-skills:code-review <base>` (not the plain `/code-review`; see step 4 of the conventions trial). Run its Standards and Spec sub-agents in parallel; sub-agents are authorised for this step in this repo.
5. Fix what the review finds in a follow-up commit.
6. Set the ticket's `Status: resolved` in that commit. The Ticket board reads the `Status:` lines, so a finished ticket left at `ready-for-agent` is still offered as work to do. When the input was a spec with no tickets, set `Status: resolved` on the spec file itself and tick nothing. When a manual criterion needs the user (a browser, hardware, an account), leave its box open, set `Status: ready-for-human` instead, and end the ticket's notes with the exact check to run; the user ticks it and resolves the ticket. A `ready-for-human` ticket still blocks the tickets that name it in `Blocked by:`, so check each of them: when one needs only the code that landed, take this ticket off its `Blocked by:` line and say why in its notes.

In Git Bash, read a file from another branch with `MSYS_NO_PATHCONV=1 git show <branch>:<path>`; without it `<branch>:<path>` is mangled as a Windows path.

## Plugin version

Bump `version` in `.claude-plugin/plugin.json`: minor for a new skill or a finished feature, patch for fixes. Make it its own commit, touching only `plugin.json`: `chore(release): bump plugin version to X.Y.Z`.
