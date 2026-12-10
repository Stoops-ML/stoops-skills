# 02: Terminal board, default view

**What to build:** `/ticket-board` exists. Run with no arguments it prints the Ticket board for the terminal: every feature that has tickets, in name order, with its Open tickets in number order. Each line shows the number, title (without its number prefix), ticket status, type when the ticket has one, a blocked or free marker naming the blocking ticket numbers, and a frontier marker. A summary line above the groups counts open and closed tickets. The skill is invocable by both the user and Claude. A script does all the parsing and the skill only runs it and relays the output.

Spec: `.scratch/ticket-board/spec.md` (Implementation Decisions; user stories 1, 2, 4–11, 13–17, 20, 21, 38, 39, 42).

**Blocked by:** 01 (Share the ticket parsing)

**Status:** resolved

- [x] The `ticket-board` skill exists, is invocable by the user and by Claude, and runs the script without parsing anything itself
- [x] A new `tests/ticket-board.test.sh`, in the style of `tests/whats-next-facts.test.sh`, checks each of the following against scratch repos:
  - [x] resolved and wontfix tickets are hidden by default, and tickets with no triage role show as open
  - [x] tickets are grouped by feature in name order and listed in number order
  - [x] a ticket is marked blocked, with the blocking numbers, until every blocker is resolved or wontfix; parenthesised text on the `Blocked by:` line is ignored
  - [x] the frontier markers match the `frontier` value the facts script prints for the same repo
  - [x] `Status:` is read plain and in bold; a ticket with no `Status:` shows as open with status `unknown`; a `Type:` line is shown
  - [x] the summary line counts open and closed tickets
  - [x] a repo with no tickets prints a one-line message
- [x] The output is plain text with no colour requirement, and no ticket file or git state changes (checked by the test)
- [x] The skill's prompt is tried by hand in this repo, with the result noted in the ticket (manual)

## Notes

The skill is `skills/ticket-board/` with `SKILL.md` (runs the script, relays its output) and `board.sh`, which does all the reading. The script runs from the repo root and takes no arguments yet; ticket 03 adds `--all` and the feature argument. Each ticket line is the number, the title padded to the feature's longest, then bracketed fields: status (`unknown` when there is no `Status:`), `type: <type>` when present, `free` or `blocked by NN, NN`, and `frontier`. A summary line, `Tickets: N open, M closed`, comes first. A feature whose tickets are all closed shows `(no open tickets)`, so it doesn't look like an empty heading; that case is also tested.

The blocked rule is now `open_blockers_of` in `lib/tickets.sh`, and `frontier_of` uses it instead of its own copy of the loop (the restatement ticket 01 left for later). Same result: `bash tests/whats-next-facts.test.sh` passes without edits. Title and type reading stay in `board.sh`, since only the board uses them.

Tests: `tests/ticket-board.test.sh`, 27 cases, all pass. It takes about two and a half minutes on Windows, so run it with `run_in_background`; ticket 06 adds it to `docs/agents/workflow.md`. Full suite: `drift-check.test.sh` 168 passed, 0 failed; the facts, templates, hook-try and syntax-check tests pass.

Trial (manual, followed by hand): the installed plugin doesn't list `ticket-board` in the session's skill list yet, so the prompt was followed by hand in this repo: `bash skills/ticket-board/board.sh` from the root printed `Tickets: 5 open, 30 closed`, the four finished features with `(no open tickets)`, and `ticket-board` with 02 free and frontier and 03–06 each blocked by the one before. `git status` showed only this work's own changes. About 25 seconds on this repo.

Review (Standards and Spec, against 06b99e4): no hard violations, and no requirement missing. Spec found that a `.md` file in `issues/` with no leading number (such as `notes.md`) broke the shared parsing. Before this change it made `frontier_of` abort with an arithmetic error, so `/whats-next` saw no frontier; after the first commit it was reported *as* the frontier, and the board counted it without listing it. The follow-up adds `is_ticket` to `lib/tickets.sh`: only a file whose name starts with its number is a ticket. `frontier_of`, `open_blockers_of` and the board all skip other files. This changes `/whats-next` only on that input, from an error and no frontier to the right frontier with no error; two new board cases cover it, including what `facts.sh` prints. Standards fixes: `frontier_of` loops over a glob instead of `$(ls … | sort)` (rule 3), `type_of` became the shared `field_of`, which `status_of` now uses, the board's variables have full names, and the skill description no longer uses "frontier marker" or "blocked or free marker" as terms. Not changed: `unknown` for a missing status (the spec asks for it), `Status: open` test data (an unrecognised value, as in the facts test), and the `workflow.md` line for the new test (ticket 06). Full suite after the fixes: `drift-check.test.sh` 168 passed, 0 failed; the board (27 cases), facts (unedited), templates, hook-try and syntax-check tests pass.
