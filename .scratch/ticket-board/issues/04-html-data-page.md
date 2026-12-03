# 04: `--html` writes the data page

**What to build:** `--html` also writes one self-contained HTML file with the board's ticket data embedded as JSON, and prints its path. It honours `--all` and the feature argument, shows when it was generated, is rewritten on every run, and needs no network or server. A plain table renders the data, so the page is already useful before the filters and chart arrive. The file lives in a gitignored directory, so regenerating it never dirties the tree.

Spec: `.scratch/ticket-board/spec.md` (Implementation Decisions: HTML output, Gitignore; user stories 22, 32–38).

**Blocked by:** 03 (`--all` and the feature argument)

**Status:** ready-for-human

- [x] `--html` writes the page to `.scratch/.status/index.html`, prints its path, and overwrites it on each run
- [x] The repo's `.gitignore` ignores that directory, and a run leaves `git status` clean (checked in `tests/ticket-board.test.sh`)
- [x] The embedded JSON, extracted from the file, equals the expected tickets, with and without `--all` and with a feature argument (checked in `tests/ticket-board.test.sh`)
- [ ] The page shows its generation time and loads no external resource (the no-external-resource check is manual: open the page offline)
- [x] No ticket file changes (checked by the test)

## Notes

`board.sh [--all] [--html] [feature]`. With `--html` the board prints as before, then a blank line and `Page: <absolute path>` to `.scratch/.status/index.html`. The page is `skills/ticket-board/page.html` with its `@@DATA@@` line replaced by the JSON and `@@GENERATED@@` by the UTC time (`Generated 2026-12-03 14:05 UTC`). The JSON sits in `<script type="application/json" id="board-data">`, and a small inline script renders it as a plain table. `<`, `>` and `&` in strings are written as `<` and so on, so a title can't close the script element.

Data: `{"all", "features": [{"name", "note"}], "counts": {"open", "closed"}, "tickets": [{"feature", "number", "title", "status", "type", "open", "blockedBy", "frontier"}]}`. `features` and `counts` follow the terminal (a feature with no tickets carries its `spec, no tickets yet` note; the counts include closed tickets even without `--all`, as the summary line does). `number` is the number as written in the file name; `status` is `unknown` for a missing `Status:`; `type` is `null` when there is none; `blockedBy` lists the open blockers and is empty for a closed ticket.

Besides the repo's `.gitignore` line, the script writes `.scratch/.status/.gitignore` containing `*`, so a run leaves the tree clean in any repo using the plugin without editing a tracked file there. The clean-tree case runs in a scratch repo with no root `.gitignore`, so it checks this.

Tests: `tests/ticket-board.test.sh` gains the `html` section (10 cases): path printed and file present, JSON with and without `--all` and with a feature argument (compared as canonical JSON through perl's `JSON::PP`), rewritten each run, generation time, no external URL, `src=`, `<link>`, `@import` or `url(` in the page, clean tree, this repo's `.gitignore`, and an unknown feature writes no page. The usage cases now expect `[--html]`. Full suite: `ticket-board.test.sh` 62 cases, all pass; `drift-check.test.sh` 168 passed, 0 failed; the facts (unedited), templates, hook-try and syntax-check tests pass.

Not done: the page wasn't opened in a browser, offline or otherwise, so the generation-time and no-external-resource criterion stays open; the test's grep for external references is a partial stand-in. Open `.scratch/.status/index.html` with the network off and check the table and the time render.

Tried in this repo: `bash skills/ticket-board/board.sh --html ticket-board` printed the board and the page path, and `git status` showed no `.scratch/.status/`. The skill's prompt (now passing `--html` and linking the path) wasn't tried through the installed plugin, which is older than this branch.

Review (Standards and Spec, against 0a1fb81): no hard violations, and nothing implemented wrongly. Fixed in the follow-up: the blockers are read once from `open_blockers_of` into both the board text and the JSON, instead of being joined and re-split by an unquoted `for b in ${blockers//,/ }`; the feature name, the ticket number and the frontier test are worked out once per row; `number` and `blockedBy` go through `json_str` like the other strings; the self-ignoring directory is described once, in the header.

Not changed:
- The script's own `.scratch/.status/.gitignore` (`*`) isn't asked for by the spec, but it is what keeps the tree clean in repos that use the plugin without editing their tracked `.gitignore`. The root `.gitignore` line stays, as the criterion asks.
- The page already follows the light/dark setting and shows the open/closed counts. Ticket 05 owns both, and should rework them with its palette and chart, not count them as done.
- The page's table repeats the board's marker words (`blocked by`, `free`, `frontier`). Ticket 05 replaces the table's rendering anyway.

Tests after the fixes: `ticket-board.test.sh` 62 cases and the syntax check pass; `drift-check.test.sh` was not re-run, as the follow-up touches no hook file (168 passed before the first commit). A headless Edge `--dump-dom` of the page for this repo (`--all ticket-board`) showed the generation time, the summary and the table rows rendered by the inline script; that was not an offline check, so the criterion stays open.

Status is `ready-for-human`: the remaining criterion is opening the page offline in a browser. Once that's done, tick it and set `resolved`, which unblocks 05.
