# Working in this repo

## Tests

Full suite: `bash tests/all.sh`, with `run_in_background`. It runs every `tests/*.test.sh` side by side, each into its own output file, prints a progress line as each suite ends, then a summary in alphabetical order with each suite's result, time and last line, the total time, and each failing suite's FAIL lines. It exits non-zero when any suite fails. `bash tests/all.sh --serial` runs one suite at a time: use it to measure a suite's own time, since side by side the suites slow each other down.

While working a ticket, `bash tests/all.sh --since <base>` runs only the suites that cover the files changed since `<base>`: committed, uncommitted, and untracked files that aren't ignored. It combines with `--serial`, and with `--list`, which prints the selected suites' names and runs none. It prints the suites it selected and why the rest were skipped. A ref git can't resolve is an error, and no suite runs.

- **Coverage header.** Each suite names what it covers in a `# Covers:` line in its leading comments: git pathspec globs relative to the repo root, space-separated (`*` also matches `/`; a directory covers everything under it). Include the scripts the tested script runs or sources, such as `lib/tickets.sh`. The word `always` among the patterns marks a suite that runs on every selective run: the fast `req-check` and `syntax-check`. A new suite needs a header; `tests/syntax-check.test.sh` checks that every suite has one and that each pattern matches a tracked file.
- **Selection**, for each changed file: a file on the ignore list (`.scratch/`, `docs/`, `.github/`, `GLOSSARY.md`, `CODING_STANDARDS.md`, `CLAUDE.md`, `.claude-plugin/plugin.json`, `tests/page-check.*`, and the trial scripts `tests/conform-trial-setup.sh`, `tests/conform-trial-check.sh`, `tests/conform-rerun-check.sh` and `tests/conventions-trial-seed.sh`; kept in `tests/all.sh`) selects nothing; a change to the runner selects every suite; otherwise the file selects each suite whose header matches it, and a suite's own file selects that suite. A file no header matches selects every suite, and the runner names it: add it to the right header if a suite does cover it.
- **Stale header.** Before a selective run, a pattern that matches no tracked file (a renamed or deleted script) stops the runner with an error naming the suite and the pattern. A full run doesn't read the headers.

Budgets, kept in `tests/all.sh`: 300 seconds for a full run, 120 seconds for a selective run (`--since`); a `--since` run that skips no suite is a full run, held to the full budget. A run over its budget prints a `WARNING:` line after the summary and keeps its exit code; a wall-clock time is too noisy on a laptop to fail a run. `ALL_BUDGET_FULL` and `ALL_BUDGET_SELECTIVE` override them, for tests.

When other agents are running tests at the same time (the implementers of `/implement-spec`), suites take several times as long. Iterate on the drift check by case name (`bash tests/drift-check.test.sh <prefix>`), and run `bash tests/all.sh --since <base>` once, on the finished work.

A run prints each suite's time, so none is recorded here. On the Windows laptop a full run is over its budget and prints the warning; `drift-check.test.sh` is the slowest suite and sets the total.

- `tests/drift-check.test.sh`: the drift check hook, at one seam. Slow: run the bare command with `run_in_background` and wait for the completion notice, or filter by case name (`bash tests/drift-check.test.sh smoke:`). Cases start from shared fixtures (`seed`, `adopted`, `restored`, `traced`, `owned`), built once per run and copied per case, and run in parallel, one worker per CPU, printed in case order once all are done. `SERIAL=1` runs them one at a time and prints as it goes, for debugging a case. The summary lists the five slowest cases.
- `tests/templates.test.sh`: the installed templates and the `/conform` skill's links to them. Fast.
- `tests/hook-try.test.sh`: `hook-try.sh`, including a non-ASCII (em dash) trailer. Fast.
- `tests/ticket-board.test.sh`: the board script (`skills/ticket-board/board.sh`) at its command line, including the data `--html` embeds in the page and when it opens the page. Slow: run it with `run_in_background`. Filter by section while working on one part (`bash tests/ticket-board.test.sh blocked`, or `html` for the page). Each repo starts as a copy of one fixture, an empty git repo built once per run. Each case copies the repo as it stands into its own directory and runs its check there as a background job, one per CPU at most, while the next states are built. The results are printed in case order once all are done. `SERIAL=1` runs each case in the foreground and prints as it goes. Most of the time is the board script itself, run once per case; on Windows more than about 4 jobs at once gains nothing. Its `readme` section checks the sample board in the README's `## The ticket board` against a real run, padding included, so a change to that sample or to the board's format runs it.
- `tests/board-refresh.test.sh`: the hook that rewrites the Ticket board's page when the tickets have changed (`hooks/board-refresh.sh`, with the rules in `lib/board-rewrite.sh`). Each case writes a page in its own scratch repo, makes a change, feeds the hook an event's JSON on stdin and reads the page's data. It runs the command `hooks/hooks.json` registers for that event and tool, so an event that isn't registered as a background hook fails too. Its `overlap:` cases run several hooks at once, from a copy of the plugin whose board script is a stand-in that logs when it starts and ends, and can wait, hang or fail. `BOARD_REFRESH_GIVE_UP=<seconds>` shortens the 60 seconds the hook allows a rewrite. Slow: run it with `run_in_background`. Filter by case-name prefix (`bash tests/board-refresh.test.sh off:`); `SERIAL=1` runs one case at a time and prints as it goes.
- `tests/ticket-perf.test.sh`: the process-count guard for `board.sh` and `hooks/board-refresh.sh` (with no page, nothing changed, and a rewrite). It runs them on 25 and 50 tickets with `PATH` set to a shim that logs each command start, and checks the count stays within a fixed bound, so a process start per ticket fails it. Subshells don't show up there; check for them in review. A command they start that the shim lacks fails the same-output check: add it to `CMDS`. Fast; it passes side by side with the other suites, since its counts, not its times, are checked.
- `tests/req-check.test.sh`: the requirements check (`lib/req-check.sh`) at its command line: area-file paths in, findings, stderr and exit code out, plus its `--statements` and `--attributes` modes. Fast.
- `tests/trace-check.test.sh`: the trace check (`lib/trace-check.sh`) at its command line, run from the root of a throwaway repo per case: findings, stderr and exit code out, in the working tree and on git trees. Slow: run it with `run_in_background`.
- `tests/runner.test.sh`: the test runner (`tests/all.sh`) at its command line. Each case copies the runner into a throwaway repo next to stub suites, which record that they ran and what else was running, so side by side and one at a time are checked by overlap, not by wall-clock time. Slow, and much slower beside the other suites: run it with `run_in_background`. Its `since:` and `stale header:` cases give each stub its own `# Covers:` header and change files in the repo before running `--since`.
- `tests/syntax-check.test.sh`: which scripts the pre-commit hook's syntax check covers (every `*.sh` git sees, tracked or untracked, not ignored), when it runs the template checks and the `smoke:` cases (with stand-in suites), and that every suite's `# Covers:` patterns match tracked files.
- A pre-commit hook (`.claude/hooks/syntax-check.sh`), the commit guard, checks every commit Claude makes: the shell syntax check, a refusal of `for` loops over `$(ls …)` or `$(find …)` in `skills/` and `lib/` scripts, and the template checks. It also runs the `smoke:` cases, beside the template checks, when the uncommitted changes (untracked files that aren't ignored included) select `drift-check.test.sh` as `bash tests/all.sh --since HEAD` would; `--list` prints that selection. If the runner can't say, they run. So a commit of docs, or of files only other suites cover, skips them, while a changed file no `# Covers:` header matches runs them. It therefore doesn't catch a `smoke:` case that `HEAD` already fails; a full run does. On the Windows laptop on 2026-12-31 it took 27 s for a docs-only change and about 115 s with the `smoke:` cases, so give a `git commit` call a 600 s tool timeout. The margin under 2 minutes is small: a case added to `smoke:` costs every drift check commit its time. A hook that runs past its `timeout` in `.claude/settings.json` blocks the commit (tried with Claude Code 2.1.358).

## CI

`.github/workflows/tests.yml` runs two jobs on every push and pull request, on Linux (`ubuntu-latest`): `tests` runs `bash tests/all.sh`, and `page` runs the browser check for the Ticket board page, `bash tests/page-check.sh --except speed` (`speed` needs an otherwise idle machine). The run is red when any suite or browser case fails, or when the browser check can't run. The `tests` job checks out the full history (`fetch-depth: 0`), which the template checks need. It is the only check of a commit Claude didn't make, and of the standard that results are the same on every OS, so fix a difference in behaviour rather than skip the case; a suite that can't run on Linux is reported to the user before anything is skipped. It doesn't run the trials.

A runner has no git identity, so a suite that commits sets its own in the repos it builds. The workflow clones `mattpocock-skills`, at a pinned tag, to where the plugin would be installed, for the README skill-name check in `templates.test.sh`; raise the tag when the plugin is updated.

## Trials and the browser check

Read `docs/agents/trials.md` before a change to the Ticket board's page or its data, to how the refresh hook is registered, to a skill, or to the installed templates: it says what to run by hand, and how.

## Writing tickets

Before a spec or ticket calls an attribute or term new, grep `templates/requirements-readme.md` and `GLOSSARY.md` for it. A name that already exists there is an extension of it, and the spec says how.

For each trial criterion, say which script checks it, or mark it manual; a criterion with no mechanical form (such as "a re-run changes nothing") invites a weaker stand-in. In a docs-only ticket the README structure check is `bash tests/templates.test.sh`; mark prose and diagram criteria (such as "the flowchart still renders") manual.

A refactor or extraction ticket whose regression check is an existing test also names at least one input that test doesn't cover (an unexpected file, an empty directory, a malformed line) and checks it, so "the old test still passes" isn't the whole check.

Commit a spec and its tickets to `main` once they are written: a worktree has only committed files, so an implementer can't read an untracked ticket.

Commit a glossary or doc edit that a ticket relies on before the ticket is worked, and in its own commit when the file also holds unrelated changes. A criterion such as "no term the glossary doesn't define" names the terms it covers, so each one can be checked against the committed glossary.

Tick a criterion that depends on a trial only after the trial ran; if it was not run, leave the box open and say so in the trial notes.

Name a skill in an acceptance criterion by its name ("the `conform` skill has…"), not by `SKILL.md`. Where its text goes (inline, or a sibling file behind a pointer) is the implementer's call under `CODING_STANDARDS.md`.

## `/implement` then review

`/implement` asks for a review before the commit, but `/code-review` needs a fixed point and an uncommitted diff against `HEAD` is empty. So:

1. Note the base before starting: `git rev-parse HEAD`.
2. Implement, running `bash tests/all.sh --since <base>` (with `run_in_background`) after each change, and once more on the finished work before step 3.
3. Tick the ticket's criteria and add its trial notes (saying so when a trial was followed by hand, and giving the `drift-check.test.sh` pass count when it was run), then commit the work.
4. Review with the base as the fixed point: `/mattpocock-skills:code-review <base>` (not the plain `/code-review`; see step 4 of the conventions trial in `docs/agents/trials.md`). Run its Standards and Spec sub-agents in parallel; sub-agents are authorised for this step in this repo.
5. Fix what the review finds in a follow-up commit.
6. Set the ticket's `Status: resolved` in that commit. The Ticket board reads the `Status:` lines, so a finished ticket left at `ready-for-agent` is still offered as work to do. When you resolve a feature's last open ticket, set `Status: resolved` on its `spec.md` too. When the input was a spec with no tickets, set `Status: resolved` on the spec file itself and tick nothing. When a manual criterion needs the user (a browser, hardware, an account), leave its box open, set `Status: ready-for-human` instead, and end the ticket's notes with the exact check to run; the user ticks it and resolves the ticket. A `ready-for-human` ticket still blocks the tickets that name it in `Blocked by:`, so check each of them: when one needs only the code that landed, take this ticket off its `Blocked by:` line and say why in its notes.

In Git Bash, read a file from another branch with `MSYS_NO_PATHCONV=1 git show <branch>:<path>`; without it `<branch>:<path>` is mangled as a Windows path.

## Plugin version and releases

`version` in `.claude-plugin/plugin.json` changes only when the user asks for a release. Finished features and fixes collect under the last released number until then, so specs and tickets leave the version alone. The format version (the `vN` marker `/conform` reads) is separate: it still moves with changes to the installed text.

To release:

1. Take the number the user names. Otherwise pick it from everything since the last `stoops-skills--v*` tag: minor for a new skill or a finished feature, patch for fixes only.
2. Bump it in its own commit, touching only `plugin.json`: `chore(release): bump plugin version to X.Y.Z`.
3. Tag that commit `stoops-skills--vX.Y.Z`.
4. Push the commit and tag only if the user asks.
