# 02: Terminal board, default view

**What to build:** `/ticket-board` exists. Run with no arguments it prints the Ticket board for the terminal: every feature that has tickets, in name order, with its Open tickets in number order. Each line shows the number, title (without its number prefix), ticket status, type when the ticket has one, a blocked or free marker naming the blocking ticket numbers, and a frontier marker. A summary line above the groups counts open and closed tickets. The skill is invocable by both the user and Claude. A script does all the parsing and the skill only runs it and relays the output.

Spec: `.scratch/ticket-board/spec.md` (Implementation Decisions; user stories 1, 2, 4–11, 13–17, 20, 21, 38, 39, 42).

**Blocked by:** 01 (Share the ticket parsing)

**Status:** ready-for-agent

- [ ] The `ticket-board` skill exists, is invocable by the user and by Claude, and runs the script without parsing anything itself
- [ ] A new `tests/ticket-board.test.sh`, in the style of `tests/whats-next-facts.test.sh`, checks each of the following against scratch repos:
  - [ ] resolved and wontfix tickets are hidden by default, and tickets with no triage role show as open
  - [ ] tickets are grouped by feature in name order and listed in number order
  - [ ] a ticket is marked blocked, with the blocking numbers, until every blocker is resolved or wontfix; parenthesised text on the `Blocked by:` line is ignored
  - [ ] the frontier markers match the `frontier` value the facts script prints for the same repo
  - [ ] `Status:` is read plain and in bold; a ticket with no `Status:` shows as open with status `unknown`; a `Type:` line is shown
  - [ ] the summary line counts open and closed tickets
  - [ ] a repo with no tickets prints a one-line message
- [ ] The output is plain text with no colour requirement, and no ticket file or git state changes (checked by the test)
- [ ] The skill's prompt is tried by hand in this repo, with the result noted in the ticket (manual)
