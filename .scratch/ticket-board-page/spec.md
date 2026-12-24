Status: ready-for-agent

# Ticket board page: read, search and act on tickets from the page

## Problem Statement

The Ticket board's page shows a chart and a table, and stops there. To read a ticket, its Spec or its map, a developer has to find the file by hand, because the page neither shows the text nor says where the file is. Each filter picks one value at a time, so "ready-for-agent and claimed" can't be asked for. Closed tickets are missing unless the page was written with `--all`, so seeing them means going back to the terminal and running it again. Search covers titles only. The page names the frontier ticket but not the command that starts it. It also looks plain, and it has to be opened by hand each time.

## Solution

`/ticket-board --html` writes one self-contained page holding every ticket, open and closed, with the full text of each ticket, Spec and map, and opens it in the browser. The page starts with closed tickets hidden, and one click shows them.

The board has a sidebar of Features and dense rows of tickets, with dropdown checkbox filters, full-text search, sorting and keyboard control. Every ticket and every Feature has its own page inside the file, with its full path, an icon that copies the path and an icon that opens it in VS Code. An "Up next" strip gives each Feature's frontier ticket and copies the command that starts it. The page flags tickets that look wrong.

It stays a read-only snapshot that works offline, and it is fast: writing it takes no longer than it does today, and it stays responsive with 500 tickets.

The terminal board keeps its present output.

## User Stories

### Running it

1. As a developer, I want `--html` to put every ticket in the page, so that I never have to run it again just to see closed ones.
2. As a developer, I want closed tickets hidden when the page opens, so that finished work does not bury what is left.
3. As a developer, I want `--html` to open the page in my browser, so that I don't have to find the file.
4. As a developer, I want a flag that writes the page without opening it, so that scripts and tests don't open windows.
5. As a developer, I want the page still written and its path printed when the browser can't be opened, so that a missing browser isn't a failure.
6. As a developer, I want the terminal board to keep showing only Open tickets unless I pass `--all`, so that the terminal stays short.
7. As a developer, I want naming a Feature with `--html` to write the whole board and start on that Feature's page, so that I land where I'm working and can still go elsewhere.

### The board

8. As a developer, I want each ticket on one line with its number, status, title, type, blocked state and criteria progress, so that I can scan many at once.
9. As a developer, I want every Feature in a sidebar with its open count and how much of it is closed, so that any Feature is one click away.
10. As a developer, I want tickets grouped by Feature with a slim bar of its statuses, so that I see progress beside the tickets it describes.
11. As a developer, I want to hover a status bar and read the exact counts, so that I don't have to judge lengths.
12. As a developer, I want to collapse a Feature's group, so that I can put it out of the way.
13. As a developer, I want to sort by number, title, status or criteria progress, so that I can find what I need in a long list.
14. As a developer, I want the headline counts to cover every ticket whatever the filters say, so that they always mean the same thing.
15. As a developer, I want a message saying everything is closed, a button that shows the closed tickets, and a tile per finished Feature, so that a finished repo doesn't look broken.

### Filters and search

16. As a developer, I want Feature, status, type and blocked filters that are dropdowns of checkboxes, so that I can show any combination.
17. As a developer, I want a Deselect all button at the top of each dropdown, so that I can clear it and tick only what I want.
18. As a developer, I want that button to become Select all when nothing is ticked, so that I can get everything back.
19. As a developer, I want each closed dropdown to say how much of it is ticked, so that I know what is being hidden.
20. As a developer, I want one Reset button that restores the starting filters, so that I can start again.
21. As a developer, I want a dropdown to stay open while I tick several boxes, so that choosing three statuses isn't three trips.
22. As a developer, I want search to cover the full text of tickets, Specs and maps, so that I can find where something was discussed.
23. As a developer, I want search to tell me when closed tickets match but are hidden, with a link that shows them, so that I don't conclude there is nothing.
24. As a developer, I want my filters, search and sort kept in the page's address, so that refresh, Back and bookmarks keep them.

### Ticket pages

25. As a developer, I want to open a ticket as its own page, so that I can read it without leaving the board.
26. As a developer, I want each ticket page to have its own address, so that I can bookmark it or open it in a new tab.
27. As a developer, I want the ticket's text shown formatted, with its criteria as ticked and unticked boxes, so that it is comfortable to read.
28. As a developer, I want the full file path on the page, so that I know exactly which file it is.
29. As a developer, I want an icon that copies the path in the form my system uses, so that I can paste it into a terminal or a prompt.
30. As a developer, I want an icon that opens the file in VS Code, so that I can edit it.
31. As a developer, I want links to the tickets it is blocked by and the tickets it blocks, so that I can follow the chain.
32. As a developer, I want links to the previous and next ticket in the Feature, so that I can read them in order.
33. As a developer, I want Back to return me to the board where I left it, with the same filters and scroll position, so that I don't lose my place.

### Feature pages

34. As a developer, I want a page per Feature with its progress and all its tickets, open first, so that I see the whole story whatever the board's filters say.
35. As a developer, I want the Feature's Spec and map shown on its page, as tabs when it has both, so that I can read what the tickets came from.
36. As a developer, I want the folder's path and the path of the Spec and the map, each with copy and VS Code icons, so that I can open the file or the whole folder.
37. As a developer, I want the folder's VS Code icon to say that it opens as a workspace, so that a new window is no surprise.
38. As a developer, I want an outline of a Spec's sections beside it, so that I can jump around a long one.
39. As a developer, I want a Feature with a Spec or a map and no tickets to have a page too, so that I can read it.

### Acting on it

40. As a developer, I want each Feature's frontier ticket in an Up next strip, so that I can see what to start.
41. As a developer, I want to copy the command that starts it, the same one `/whats-next` would give, so that the two never disagree.
42. As a developer, I want to see the command before I copy it, so that I know what I'm pasting.
43. As a developer, I want tickets with a missing or unrecognised status flagged, so that a mistake in a file is visible.
44. As a developer, I want no such flag for a missing status on a wayfinder ticket, so that normal tickets don't look wrong.
45. As a developer, I want a ticket that waits on a ticket that doesn't exist flagged, so that I can fix the reference.
46. As a developer, I want a resolved ticket with unticked criteria flagged, so that unfinished work isn't hidden.
47. As a developer, I want the page to say how old it is and to copy the command that refreshes it, so that I don't trust a stale snapshot.

### Comfort

48. As a keyboard user, I want `/` to reach search, `j` and `k` to move between tickets and Enter to open one, so that I don't need the mouse.
49. As a keyboard user, I want every control reachable with Tab and its focus visible, so that I can use the whole page.
50. As a developer, I want the page to follow my system's light or dark setting, with a toggle that is remembered, so that it suits where I am.
51. As a developer with colour blindness, I want every status written as text beside its colour, so that colour is never the only cue.
52. As a developer on a narrow window, I want the page to fit without scrolling sideways, so that I can keep it beside my editor.
53. As a developer, I want links inside a ticket or Spec to other tickets, Specs and maps to open their page on the board, and links to other repo files to open in VS Code, so that references work.

### Speed and safety

54. As a developer, I want the page written no slower than today, so that I keep using it.
55. As a developer with hundreds of tickets, I want the board to load and respond at once, so that it stays useful as the repo grows.
56. As a developer, I want the page to work offline with no network requests, so that nothing about my work leaves my machine.
57. As a developer, I want text in a ticket shown as text and never run as code, so that a file can't do anything to the page.
58. As a developer, I want the skill to change no ticket file, so that looking at the board never alters the work.

## Implementation Decisions

- **Settled by a prototype.** Three designs were compared on this repo's tickets. The choice is the Workbench layout (Feature sidebar, dense one-line rows, a ticket's details in a side column), with two parts taken from the others: a section outline beside Specs, and tiles for finished Features when everything is closed. The prototype sits next to this Spec with its verdict in its notes. It answers what the page looks like and is not code to promote.
- **The board script stays the one interface.** Its arguments become `[--all] [--html] [--no-open] [feature]`.
  - `--all` affects only the terminal output. The page always holds every ticket.
  - `--no-open` matters only with `--html` and is accepted without it.
  - A Feature name limits the terminal output as now. With `--html` the page still holds every Feature and starts on the named one. An unknown name still fails and writes no page.
  - `Page: <path>` remains the last line of output.
- **Opening the page** uses the platform's own opener and starts at most one more process. A failure to open is not a failure of the run.
- **The start page travels in the data**, not in the address handed to the opener, because an opener may drop the part after `#`. It applies only when the page's address names nothing.
- **Ticket parsing stays shared.** Status, blockers, the frontier and titles come only from the shared ticket library, so the board and `/whats-next` keep agreeing. The page derives nothing that library already decides.
- **What the page's data gains:** the repo root; each ticket's path, all its blockers as written as well as the open ones, and its text; each Feature's path, and its Spec and map text; the start Feature; the time it was generated in a form the page can compute an age from. Text is embedded exactly as written.
- **Data is split in two.** The board's own data is separate from the full texts. The page reads the texts only when a ticket or Feature is first opened or a search is first made, and turns markdown into a page only for the one being opened.
- **One process reads every text.** Files are read inside the one process that already encodes the page's data. No process or subshell is started per ticket or per Feature.
- **Up next command.** `/wayfinder <map>` for a Feature with a map and no Spec, `/implement <ticket>` for any other. This is `/whats-next`'s own split between map and Spec frontiers.
- **Addresses** live after the `#`: the board with its filters, search and sort; a ticket by its Feature and number; a Feature, with which of Spec or map is showing. If two tickets in a Feature share a number, each must still be reachable, so the file name tells them apart. An address naming something that no longer exists shows the board.
- **Filters.** Ticked means shown. The starting state is everything ticked except `resolved` and `wontfix`. Nothing ticked in a filter shows no tickets. With only one of blocked and free ticked, closed tickets don't show, since they are neither. Filters act on the board alone, never on a Feature's page or the headline counts.
- **Up next** ignores the filters.
- **Problem flags.** An unrecognised status; a missing status, in a Feature without a map; a blocker number with no ticket in that Feature; `resolved` with at least one unticked criterion. Flags are derived when the page is made or shown and never recorded.
- **Criteria progress** counts the ticket's checkbox lines, ticked and all. A ticket with none shows no progress.
- **Paths** are absolute and in the system's native form for display and copying (backslashes on Windows). Special characters are escaped in the VS Code links.
- **Copying** works from a page opened as a file, with a fallback where the clipboard API is refused, and says when it has worked.
- **The markdown shown** covers what tickets and Specs here use: headings, paragraphs, nested lists, task lists, tables, fenced code, quotes, rules, bold, italic, code spans and links. Anything else appears as plain text. All text is escaped before any markup is added, and only web links and links within the repo become links. The header fields already shown on the page (title, status, type, blockers) aren't repeated in the body. Plain mentions such as "ticket 05" stay as text.
- **The chart section goes.** Each Feature's status bar replaces it. Status colours keep the validated palette the page uses today.
- **Speed limits.**
  - Writing the page takes no longer than before the change, about 1.9 s in this repo on the Windows laptop with 63 tickets.
  - The number of processes started stays bounded and does not grow with tickets or Features.
  - With 500 tickets, the board loads within 300 ms, and filtering, searching or opening a ticket takes under 50 ms.
  - No libraries, web fonts or network requests.
- **The skill's prompt** stays a thin relay: it runs the script, relays the output and gives the page's path. It gains `--no-open` and the new meaning of `--all`.
- **Glossary.** **Feature** is new and **Ticket board** is reworded. Both are already written in `GLOSSARY.md`, and must be committed before the first ticket is worked.
- **README.** The Ticket board section describes the page as it now is.
- **ADR.** None: every decision here is cheap to reverse.
- **Requirements.** None change: this repo has no Requirements files.
- **Plugin version.** A minor bump in its own commit, as for any finished feature.

## Testing Decisions

- **What makes a good test:** it runs the board against a small scratch repo and checks what a user would get: the lines printed, the data in the page, or what the opened page shows. It never checks styling or how the script or the page is written.
- **Main seam: the board script's command line**, in the existing ticket board suite. New or changed cases:
  - The page's data holds closed tickets with and without `--all`, while the terminal output differs only by `--all`.
  - A Feature argument leaves the page's data whole and sets the start Feature.
  - Every ticket's path, blockers and text, and every Spec's and map's text, are in the data. Text round-trips with quotes, backslashes, tabs, non-ASCII characters, CRLF line endings and a literal closing script tag.
  - The Up next command for a Feature with a Spec, with a map only, with both, and with neither.
  - `--html` runs the opener once with the written page, `--no-open` never runs it, and a failing or missing opener still exits 0 with the path last. A stub opener on `PATH` stands in for the real one, so no test opens a window.
  - No ticket file changes, and the tree stays clean.
  - Inputs today's tests don't cover: an empty ticket file, a file with no final newline, two tickets with one number, and a repo path containing a space.
- **Process-count guard:** the existing suite keeps its fixed bound for `--html` at 25 and 50 tickets. If the bound rises for the opener, it rises by one.
- **Second seam: the written page in a real browser.** One new check builds a scratch repo, writes the page with the board script and drives it in Chrome through `uv`. It covers:
  - the starting filters, Deselect all and Select all, and Reset
  - the hidden closed matches in search, and filters surviving a reload
  - ticket and Feature pages, Back returning to the same place, and the start Feature
  - links between tickets, and the path and VS Code link of a ticket whose path has a space
  - each problem flag, the everything-is-closed view, and keyboard movement
  - markdown containing HTML and script, shown as text
  - no script errors, no network requests, and no sideways scroll at 400 px
  - the load and response limits at 500 tickets
- **When the browser check runs:** by hand, whenever the page changes. It is not part of the full suite or the commit hook, and it stops with a clear message when Chrome or `uv` is missing. The workflow doc says so, and a ticket that changes the page records its result.
- **Checked by hand and recorded on the ticket:** the copy and VS Code icons against real files, how the page looks in light and dark, and the time to write the page before and after.
- **Prior art:** the ticket board suite's page-data cases, which extract the embedded JSON and compare it; the process-count suite with its shim directory; the prototype's own browser run.

## Out of Scope

- Editing tickets from the page: changing a status, claiming or resolving.
- A live page, a local server or file watching.
- Changing the terminal board's output format.
- A drawn dependency graph, a kanban view, last-changed dates or any history over time.
- Linking plain mentions of tickets in running text.
- Editors other than VS Code.
- Trackers other than local markdown files under `.scratch/`.
- Sharing, publishing or committing the page.
- Any change to `/whats-next` or its decision table.

## Further Notes

- The prototype measured 74 tickets, not 500: loads were usually 20–65 ms with a slowest first load of 275 ms, and each page drew in under 8 ms. The 500-ticket limit is a target nobody has measured yet. Its timings are from headless Chrome on the Windows laptop.
- Where the 1.9 s goes hasn't been profiled; do that before optimising. Most of it was system time, which suggests process starts and file access. All tickets, Specs and maps here come to about 410 KB.
- The page now holds the full text of every ticket and Spec. It stays gitignored, but anyone who is sent the file can read all of it.
- The original board's Spec (`ticket-board`) said the page includes closed tickets only when asked. This Spec replaces that decision; the old one stays as written.
- Existing page-data tests assert the old rules (`all`, and a Feature argument limiting the data), so they change with this work rather than pass unedited.
