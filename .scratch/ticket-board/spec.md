Status: ready-for-agent

# Ticket board

## Problem Statement

Tickets are one markdown file each under `.scratch/<feature>/issues/`, and their only status is a `Status:` line inside the file. To know where the work stands, a person has to open files or ask `/whats-next`, which recommends a single next step and shows nothing else. There is no way to see all the tickets at once, to see what is still open without wading through the finished ones, or to tell which open tickets are blocked and which are free to start. The state of the work is spread across many files, and nothing summarises it.

## Solution

A `/ticket-board` skill that shows the Ticket board: every feature's tickets and their ticket statuses, in the terminal. By default it shows only Open tickets, grouped by feature, so what is left to do is the first thing you see. A flag adds the resolved and wontfix tickets. A second flag writes a self-contained HTML page of the same data to a gitignored path, where tickets can be filtered by feature, status, type and blocked state, searched by title, and summarised in a chart of statuses per feature. The page is a snapshot, rewritten each time the skill runs. The skill only reads ticket files; it changes none of them.

## User Stories

1. As a developer, I want to see every feature's open tickets in one place, so that I know what work is left without opening files.
2. As a developer, I want open tickets shown by default, so that finished work does not bury what still needs doing.
3. As a developer, I want a flag that adds resolved and wontfix tickets, so that I can see the whole history when I need it.
4. As a developer, I want tickets grouped by feature, so that I can see how far along each effort is.
5. As a developer, I want each ticket to show its number, title and ticket status, so that I can recognise it and know where it stands.
6. As a developer, I want a ticket's type shown when it has one, so that I can tell a research ticket from a task.
7. As a developer, I want blocked tickets marked, so that I do not pick up work that cannot start yet.
8. As a developer, I want each blocked ticket to name the tickets it waits on, so that I know what to finish first.
9. As a developer, I want a ticket whose blockers are all resolved shown as free, so that I can see what is ready to start.
10. As a developer, I want the frontier tickets marked, so that the board agrees with what `/whats-next` would recommend.
11. As a developer, I want blocked to be worked out from the blockers' statuses and never recorded, so that it cannot go stale.
12. As a developer, I want to name one feature and see only its tickets, so that I can focus on one effort.
13. As a developer, I want a count of open and resolved tickets, so that I can tell progress at a glance.
14. As a developer, I want wontfix tickets counted as closed, not open, so that abandoned work does not look unfinished.
15. As a developer, I want tickets with no triage role to count as open, so that tickets written by `/to-tickets` appear.
16. As a developer, I want tickets to appear whether `Status:` is written plain or in bold, so that older and newer files are both read.
17. As a developer, I want a ticket with no `Status:` line shown as open with an unknown status, so that a mistake in a file is visible, not hidden.
18. As a developer, I want features with a wayfinding map included, so that the board covers every kind of effort.
19. As a developer, I want features that have a Spec but no tickets yet shown as such, so that I can see work that has not been broken down.
20. As a developer, I want a repo with no tickets to get a plain one-line message, so that an empty board is not mistaken for an error.
21. As a developer, I want the terminal output readable without colour, so that it works in any terminal and when copied into a note.
22. As a developer, I want an HTML page of the board, so that I can explore it more comfortably than a terminal allows.
23. As a developer, I want the page to filter by feature, so that I can narrow it to one effort.
24. As a developer, I want the page to filter by ticket status, so that I can see only, say, the claimed tickets.
25. As a developer, I want the page to filter by type, so that I can see only the research tickets.
26. As a developer, I want the page to filter by blocked or free, so that I can find what I can start now.
27. As a developer, I want to search tickets by title on the page, so that I can find one without scrolling.
28. As a developer, I want a chart of ticket statuses per feature, so that I can compare how far each effort has got.
29. As a developer, I want the chart to give a headline count of open against resolved, so that overall progress is one glance.
30. As a developer with colour blindness, I want every status shown as a text label as well as a colour, so that colour is never the only cue.
31. As a developer, I want the page to follow my light or dark setting, so that it is comfortable to read.
32. As a developer, I want the page to work offline with no server, so that I can open it from the file system.
33. As a developer, I want the page to include resolved and wontfix tickets only when I asked for them, so that it agrees with the terminal view.
34. As a developer, I want the page rewritten each time I run the skill, so that it reflects the current files.
35. As a developer, I want the page to say when it was generated, so that I know how stale a snapshot is.
36. As a developer, I want the skill to tell me the path of the page it wrote, so that I can open it.
37. As a developer, I want the page kept out of git, so that regenerating it never dirties the tree or triggers the drift check.
38. As a developer, I want the skill to change no ticket files, so that looking at the board can never alter the work.
39. As a user, I want Claude to be able to run the board when I ask where things stand, so that I do not have to type the command.
40. As a plugin maintainer, I want the ticket parsing shared with `/whats-next`, so that the board and the recommendation can never disagree about a ticket's status or blockers.
41. As a plugin maintainer, I want `/whats-next` behaving exactly as before, so that sharing the parsing is not a behaviour change.
42. As a plugin maintainer, I want the board tested against small scratch repos, so that a slip in the parsing is caught before it ships.
43. As a new reader of the glossary, I want **Ticket**, **Ticket status**, **Open ticket** and **Ticket board** defined, so that the words mean one thing across the repo.
44. As a user following the README, I want the board explained with its two flags, so that I know it exists and how to use it.

## Implementation Decisions

- **New skill, `ticket-board`**, invoked as `/ticket-board` and invocable by both the user and Claude (no `disable-model-invocation`). It is read-only with respect to tickets.
- **One script is the interface.** A bash script inside the skill takes an optional feature name and two flags, `--all` and `--html`, and prints the Ticket board to the terminal. With `--html` it also writes the HTML page and prints its path. The skill's prompt only runs the script, relays its output and reports the page path; it does no parsing of its own.
- **Open ticket** means a ticket whose ticket status is neither `resolved` nor `wontfix`. The default view shows only open tickets. `--all` adds the rest. The same rule applies to the HTML data, so the page matches the terminal.
- **Ticket status values** are those in `docs/agents/triage-labels.md` plus `claimed` and `resolved`. A ticket with no `Status:` line, or an unrecognised value, is open and shown with its status as `unknown` (or the unrecognised text), never dropped.
- **Blocked is derived.** A ticket is blocked when any ticket named by its `Blocked by:` line is not `resolved` or `wontfix`. Text in parentheses on that line is ignored, as `whats-next` already does. Blocked is never stored.
- **Frontier marker.** A ticket is marked as frontier by the same rule `/whats-next` uses (ready-for-agent or no triage role, unblocked, unclaimed, first by number within a feature), so the two agree.
- **Scope and grouping.** Every directory under `.scratch/` that has tickets is a feature, listed in name order, with its tickets in number order. Features with a map are included. A feature with a Spec and no tickets is listed with a note saying so. An optional argument limits the view to one feature; an unknown feature name prints a clear message and the list of known features.
- **Per-ticket line.** Number, title (the first heading, without its number prefix), ticket status, type when present, a blocked or free marker with the blocking ticket numbers, and the frontier marker.
- **Summary line.** A count of open and closed tickets overall, shown above the groups.
- **Terminal output** uses plain text with no colour requirement. Statuses are spelled out in words.
- **HTML output.** One self-contained file with the ticket data embedded as JSON, a small amount of inline script and style, and no network access or external assets. It is written to `.scratch/.status/index.html`, which is gitignored, and it is rewritten on every run. It shows the generation time. Filters: feature, ticket status, type, blocked or free, plus a title search. A chart shows a stacked bar of ticket statuses per feature and a headline count of open against resolved. Every status carries a text label in addition to its colour. Colours come from a palette that stays distinguishable in light and dark, and the page follows the viewer's colour scheme. Chart and layout follow the `dataviz` guidance.
- **Not a live view.** There is no server and no file watching. The page is a snapshot; running the skill again refreshes it.
- **Shared parsing.** The functions that read a ticket's status, its blockers, its number and whether it is open, and that find the frontier, are extracted from `skills/whats-next/facts.sh` into one shared file that both `facts.sh` and the board script load. The extraction changes no behaviour of `/whats-next`. The `/whats-next` decision table is not changed and gains no row.
- **Gitignore.** The repo's `.gitignore` gains the page's directory. The skill does not create or edit any other tracked file.
- **Glossary.** **Ticket**, **Ticket status**, **Open ticket** and **Ticket board** are defined in `GLOSSARY.md`. This is already written.
- **README.** The user guide gains a short section on `/ticket-board` and its two flags.
- **ADR.** None. Every decision here is cheap to reverse, and "derived, not stored" is already ADR 0001.
- **Plugin version.** Bumped as for any new skill, following how the repo has bumped it for earlier skills.

## Testing Decisions

- **What makes a good test:** it runs the board against a scratch repo and checks what comes out, not how the script is written. It checks which tickets appear, in what order, with what markers, and what data the HTML file contains, never the HTML's styling or the script's internals.
- **One seam: the board script's command line**, tested by a new `tests/ticket-board.test.sh`. It builds small scratch repos, one per fact, as `tests/whats-next-facts.test.sh` does, and checks the printed lines. Cases:
  - Default view omits resolved and wontfix; `--all` includes them.
  - Grouping by feature, ordering by ticket number, and the feature argument, including an unknown feature.
  - Blocked and free markers, with blockers named; blocked clears when the blockers resolve; parenthesised text on the `Blocked by:` line is ignored.
  - Frontier marker agrees with the `frontier` value `facts.sh` prints for the same repo.
  - `Status:` written plain and in bold; a missing `Status:`; a ticket with a `Type:` line.
  - A feature with a map, and a feature with a Spec and no tickets.
  - An empty repo prints the one-line message.
  - `--html` writes the file at the expected path, prints the path, embeds the ticket data (checked by extracting the JSON and comparing it to the expected tickets, honouring `--all`), and leaves every ticket file and the git tree unchanged.
- **Shared parsing regression:** the existing `tests/whats-next-facts.test.sh` must pass unchanged after the extraction. It is the check that `/whats-next` behaves as before; it is not a second seam.
- **Tried by hand, not tested:** the skill's prompt, and how the page looks and behaves in a browser (filters, chart, light and dark, text labels). Skills are prompts and are tried by hand, as `docs/agents/workflow.md` describes. The ticket that builds the page records that the page was opened and tried.
- **Prior art:** `tests/whats-next-facts.test.sh` (scratch-repo builders `new_repo`, `ticket`, `expect`) and its `facts.sh` key=value output.
- `docs/agents/workflow.md` gains a line for the new test file, and the pre-commit syntax check should cover the new script.

## Out of Scope

- A live page that refreshes itself, a local server, or file watching.
- Editing tickets from the board: changing a status, claiming or resolving. The board is read-only.
- Showing Specs, maps, requirements or ADRs beyond noting a feature that has a Spec and no tickets.
- Burndown history or any record over time; the board shows the current state only.
- A new row in the `/whats-next` decision table.
- Supporting any issue tracker other than local markdown files under `.scratch/`.
- Sharing or publishing the page, or committing it.

## Further Notes

- The statuses in use today are `resolved`, `ready-for-agent`, `claimed`, `needs-triage`, `needs-info`, `ready-for-human` and `wontfix`. Some existing ticket files write `Status:` in bold and some carry a `Type:` line, so the parser must accept both forms.
- `frontier_of` in `facts.sh` already decides what counts as the frontier; reuse it rather than restating the rule.
- Per `docs/agents/workflow.md`, a ticket that depends on a trial says which script checks each criterion or marks it manual.
