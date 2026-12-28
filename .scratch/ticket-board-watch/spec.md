Status: ready-for-agent

# Ticket board watch: hand edits, Feature page filters and a tidier sidebar

## Problem Statement

A developer who keeps the Ticket board's page open finds that:

- A ticket, Spec or map they edit by hand doesn't show until Claude next does something in the repo. There is no way to ask the page for a refresh.
- A Feature's page has no filters or search. It lists every ticket, open and closed, however many there are.
- The sidebar lists every Feature, so completed ones and ones without tickets crowd out the Features with work left.
- The sidebar's "X open Y closed" doesn't say how many Features those tickets are spread over.
- The button that copies `/ticket-board --html` is of no use now that the page rewrites itself.
- A Spec or map can only be reached through its Feature, with no one place that lists them.

## Solution

A **watcher** runs while the page is open and rewrites it when files under `.scratch/` change, whoever changed them. The page shows whether it is watching and can pause it. The watcher stops when the board is closed.

A Feature's page gets the board's filters, search and sort. The sidebar shows only Features with tickets, hides completed ones unless asked, and counts Features beside tickets. A new "Specs and maps" page lists every Feature's documents. The copy-command button goes.

## User Stories

### The watcher

1. As a developer, I want tickets I edit by hand to show on the open page within a few seconds, so that I don't have to prompt Claude to see them.
2. As a developer, I want files added, renamed or deleted outside Claude, including by `git pull` or a branch switch, to show too, so that the page matches my checkout.
3. As a developer, I want `/ticket-board --html` to start the watcher, so that there is nothing extra to remember.
4. As a developer, I want to start the watcher from a terminal with `board.sh --watch`, so that I can watch the board with no Claude session open.
5. As a developer, I want the watcher to stop about 2 to 3 minutes after I close the last board tab, so that nothing stays running that I'm not using.
6. As a developer, I want the watcher to stay running while the board is open in a background tab, so that it is up to date when I return.
7. As a developer, I want the watcher to stop when the Claude session or terminal that started it ends, so that it leaves no process behind.
8. As a developer with several board tabs, I want the watcher to run while any of them is open, so that closing one doesn't stop the others' updates.
9. As a developer who runs `/ticket-board --html` again, I want no second watcher for the same repo, so that two don't rewrite the page at once.
10. As a developer with two worktrees or repos, I want each to have its own watcher, so that they don't mix.
11. As a developer, I want deleting the page to stop the watcher, so that deleting still turns live updates off.

### Seeing and controlling the watcher

12. As a reader, I want the page to say "Watching" while a watcher answers, so that I know hand edits will show.
13. As a reader, I want the page to say "Not watching for changes" and name `/ticket-board --html` when no watcher answers, so that I know how to start one.
14. As a reader, I want a Pause button, so that hand edits don't rewrite the page while I'm in the middle of them.
15. As a reader, I want the paused page to say "Paused: Claude's edits still update", so that an update while paused doesn't surprise me.
16. As a reader, I want a Resume button that also brings in what changed while paused, so that the page catches up at once.
17. As a reader, I want the paused setting to survive a reload and to be the same in every tab, so that the page never disagrees with the watcher.
18. As a reader, I want the state to update without reloading, so that it is true when the watcher stops while I'm looking.
19. As a developer, I want only my own board page able to control the watcher, so that another web page I visit can't.
20. As a developer, I want the watcher to listen only on my own machine, so that nothing on the network can reach it.

### Feature pages

21. As a reader, I want search, Status, Type, Blocked, Reset and Sort on a Feature's page, so that I can narrow its tickets as I do on the board.
22. As a reader, I want those selections shared with the board, so that a filter I set there still applies when I open a Feature.
23. As a reader, I want no Feature filter on a Feature's page, so that there is no control that means nothing there.
24. As a reader, I want resolved and wontfix tickets hidden by default on a Feature's page, so that it behaves as the board does.
25. As a reader on a completed Feature's page, I want it to say everything is closed and offer to show the closed tickets, so that the list isn't just empty.
26. As a reader, I want the filter dropdowns' counts to be of this Feature's tickets, so that they tell me what ticking will show.
27. As a reader, I want the filters to narrow only the ticket list, so that the Spec and map stay whole.
28. As a reader, I want reload, Back and bookmarks to keep the filters on a Feature's page, so that I don't set them again.
29. As a keyboard user, I want `/` on a Feature's page to reach its search box, so that I stay on the page.
30. As a reader, I want a search that also matches closed tickets to say so and offer to show them, so that I don't miss a hit.

### Sidebar and counts

31. As a reader, I want Features without tickets left out of the sidebar, so that it lists only Features with work items.
32. As a reader, I want them left out of the Feature filter too, so that I'm not offered a choice that can't match.
33. As a reader, I want a "Hide completed features" checkbox that is on by default, so that the sidebar shows what is left.
34. As a reader, I want that checkbox to affect only the sidebar, so that the board and search still cover completed Features.
35. As a reader, I want my choice remembered between visits, so that I set it once.
36. As a reader, I want "X open across A features and Y closed across B features", so that I know how spread out the work is.
37. As a reader, I want A and B to count every Feature with at least one open or closed ticket, whatever the checkbox says, so that they match X and Y.

### Specs and maps

38. As a reader, I want a "Specs and maps" link under "All tickets", so that I can find any document from one place.
39. As a reader, I want that page to list every Feature with a Spec or map, including completed Features and ones without tickets, so that none is out of reach.
40. As a reader, I want each entry to link to each document and say how the Feature's tickets stand, so that I can pick the one I want.

### The button

41. As a reader, I want the copy-command button gone, so that the sidebar holds only what I use.

## Implementation Decisions

- **This replaces a decision.** The `ticket-board-live` Spec put a watcher process and a local server out of scope, and relied on the refresh hook alone. This Spec adds both, for the developer's own edits. The old Spec stays as written, and the hook keeps behaving as it does.

### Prove first

Before the rest of the watcher is built, a short trial must show, in the developer's own browser and on Windows:

- A page opened from disk can reach a listener on the loopback address, without a block or a prompt on each load. Stopping with the board and the Pause button both depend on this. If it fails, go back to the developer before choosing another approach.
- A background command that Claude Code starts lives as long as the session and takes the watcher with it when the session ends, as closing a terminal does.

### The watcher

- **Started** by `board.sh --watch`, which writes the page and then watches until it is told to stop. With `--html` it also opens the page, unless `--no-open` is given. It runs in the foreground of whatever started it.
- **The skill** starts it, as a background command, after writing the page for `--html`. The skill's prompt stays a thin relay otherwise.
- **One per repo.** A second start says one is already running and ends. The claim is a lock the system drops when its holder ends, however it ends.
- **It talks to the page** over HTTP on the loopback address only, on a free port. It writes the port and a random token to a file beside the page, which the page loads as a script, as it loads the version file. So a page written earlier finds a watcher started later. A request without the token is refused.
- **Check-ins.** Every 2 seconds an open page asks the watcher for its state, which is watching or paused. The same channel carries Pause and Resume.
- **It exits** when no check-in has arrived for about 150 seconds (also counted from its start), when the page is deleted, or when what started it ends. 150 seconds is longer than the once-a-minute limit browsers put on timers in background tabs. A tab the browser has put to sleep stops checking in, so the watcher exits, and the woken page says it isn't watching.
- **Rewriting.** It looks every 2 seconds for changes, by the same rule as the hook: anything the page shows that changed after the last good write began reading. It shares that rule, the rewrite claim, the give-up time and the failure record with the hook, from one place in `lib/`, so the two never rewrite at once and a failure shows the same way.
- **Paused**, it answers check-ins and rewrites nothing. The hook isn't affected. On resume it looks at once.
- **Cost.** Looking and finding nothing changed starts no process that grows with tickets or Features.
- **Runtime.** Bash, git, coreutils and the perl that ships with Git Bash.

### The page

- **Watcher state** sits in the sidebar footer beside the page's age: "Watching" with Pause, "Paused: Claude's edits still update" with Resume, or "Not watching for changes" naming `/ticket-board --html`, with no button. The age and "Last update failed" stay.
- **The copy-command button is removed.** The "Up next" strip, the frontier marker and the ticket page's start command stay.
- **One set of filters.** Status, Type, Blocked, search and sort are shared by the board and the Feature pages, and a Feature page's address carries them as the board's does. The Feature filter is the board's alone and doesn't affect a Feature's page.
- **A Feature page** filters its ticket list only, keeping open tickets first. A Feature without tickets shows its note as now, with no filter row.
- **Features without tickets** (only a Spec or map) appear in neither the sidebar nor the Feature filter, and get no tile on the board's all-closed view. Their pages still work by address, and `board.sh` with such a Feature's name still starts the page there.
- **Completed feature** is as the glossary defines it. "Hide completed features" hides these from the sidebar only, is on by default, and is remembered in the browser as the light and dark choice is.
- **Counts** read "X open across A features and Y closed across B features", in the singular where a number is 1.
- **Specs and maps** is a page of its own with its own address, reached from a sidebar link under "All tickets". It lists Features in name order, each with its ticket counts or note and a link to each document. It reloads and keeps its place as other pages do.

### Around it

- **README.** The page's section covers the watcher, how it starts and stops, and the new sidebar. It no longer says the page makes no network request: it talks to the watcher on the reader's own machine and nothing else.
- **Workflow doc.** Describes the new suite.
- **Skill description.** Mentions `--watch`.
- **Requirements.** None change: this repo has no Requirements files.
- **Plugin version.** A minor bump in its own commit.

## Testing Decisions

- **What makes a good test:** it does what a developer, the page or a browser does, and checks what they would get: the page's data, the watcher's answer, what the tab shows, whether a process is still running. It doesn't check the names of working files or how the watcher takes turns with the hook.
- **Seam 1, new: the watcher at its command line.** A new suite, run by the full test run, starts it in a scratch repo, sends the requests a page would and changes files. Cases: a ticket added, changed, renamed and deleted by hand is rewritten; nothing changed, nothing rewritten; paused, nothing rewritten, then resume catches up; a request without the token is refused; it exits after check-ins stop, when the page is deleted and when its parent ends; it stays while check-ins continue; a second start ends at once; a failing rewrite is recorded and a good one clears it; nothing is listening beyond loopback. The time limit is shortened by an environment variable, as the hook's give-up time is for its tests. Cases that assert nothing happened first show the watcher would have acted.
- **Seam 2, existing: the written page in a real browser**, in the hand-run browser check. Feature page filters, their sharing with the board, reload and Back, and the completed-Feature view; the sidebar rules, the checkbox and its memory; the counts; the Specs and maps page; the button's absence; and the three watcher states with a real watcher, including Pause and Resume from two tabs. The check for network requests allows the page's own files on disk and its watcher, and nothing else.
- **Seam 3, existing: the board script's command line**, for the new argument and any data added to the page.
- **The refresh hook's suite** keeps passing unchanged after its shared parts move to `lib/`.
- **Process-count guard:** the existing suite gains the watcher's idle look, with a fixed bound at 25 and 50 tickets.
- **By hand, recorded on the ticket:** that the skill starts the watcher in a real session, that it stops after the tab is closed and when the session ends, and that a tab left in the background for over five minutes is still watched.
- **Prior art:** the refresh hook's suite (scratch repos, overlap cases, a stand-in board script), the ticket board suite's page-data cases, the process-count suite's shim, and the browser check's `live`, `feature` and `clean` groups.

## Out of Scope

- A Start button in the page, or registering a link type or desktop app to launch the watcher.
- A separate window for controlling the watcher.
- Pausing the refresh hook.
- Editing tickets from the page.
- Removing or changing the "Up next" strip.
- Hiding completed Features anywhere but the sidebar.

## Further Notes

- The two halves are independent: the page changes (stories 21 to 41) need nothing from the watcher and can be built alongside it.
- A repo that already has a page gets the new one at its next rewrite. A tab open on the old page needs one reload by hand.
- `GLOSSARY.md` gained **Completed feature** while this was designed. Commit it before a ticket relies on it.
