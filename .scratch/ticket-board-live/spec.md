Status: ready-for-agent

# Ticket board live: the page follows the tickets

## Problem Statement

The Ticket board's page is a snapshot. Once `/ticket-board --html` has written it, nothing changes it until someone runs the command again and reloads the tab. A developer who keeps the page open while Claude works sees tickets as they were when the page was written: a claimed ticket still looks free, ticked criteria still look unticked, and new tickets are missing. The page says how old it is, but not whether anything has changed since.

## Solution

Once a page has been written in a repo, it stays up to date. When Claude, or a subagent, adds, changes, renames or deletes anything the page shows, the plugin rewrites the page in the background, and an open tab reloads itself within a few seconds, with the reader's place kept. Claude never waits for it.

The developer's own edits, and those a `git pull` brings in, are picked up the next time they send a prompt or Claude acts in that repo.

There is nothing to start or stop. Writing the page once turns this on for the repo; deleting the page turns it off. If a rewrite fails, the last good page stays and says so.

## User Stories

### Following the work

1. As a developer, I want the page to change when Claude changes a ticket's status, so that I can see what is claimed and what is done.
2. As a developer, I want criteria progress to move as Claude ticks criteria, so that I can follow a long `/implement` without reading the terminal.
3. As a developer, I want new tickets to appear on the page, so that `/to-tickets` fills the board while I watch.
4. As a developer, I want a deleted or renamed ticket to leave the page or change its name there, so that the page doesn't show files that are gone.
5. As a developer, I want changes to a Spec or a map to show too, so that the text I read is the text in the file.
6. As a developer, I want a new Feature to appear in the sidebar, so that I don't have to run the command again for each effort.
7. As a developer, I want changes to show within a few seconds while Claude is still working, so that the page is useful during a long turn.
8. As a developer, I want changes made by subagents to show, so that parallel work is on the board too.
9. As a developer, I want changes made through a shell command to show as well as those made with an editing tool, so that it doesn't matter how Claude changed the file.
10. As a developer, I want Up next, blocked states, flags and counts to follow the tickets, so that every part of the page agrees.

### My own edits

11. As a developer, I want tickets I edit myself to be picked up when I next send a prompt, so that the page catches up without a command.
12. As a developer, I want tickets brought in by `git pull` or a branch switch to be picked up the same way, so that the page matches my checkout.
13. As a developer, I want the page checked once more when Claude finishes, so that nothing changed during the turn is left out.

### Keeping my place

14. As a reader, I want the open tab to reload itself, so that I don't have to click anything.
15. As a reader, I want to stay on the same ticket, Feature page or board, so that an update doesn't take me elsewhere.
16. As a reader, I want my scroll position kept on every kind of page, so that I can go on reading where I was.
17. As a reader, I want my filters, search and sort kept, so that I keep the view I set up.
18. As a reader, I want the Features I collapsed to stay collapsed, so that each update doesn't open them again.
19. As a keyboard user, I want the focused ticket or search box to stay focused, so that `j`, `k` and typing carry on.
20. As a reader, I want no reload while I'm typing in search, so that I don't lose letters.
21. As a reader, I want no reload while a dropdown is open, so that it doesn't close under my pointer.
22. As a reader, I want a reload that was held back to happen once I'm done, so that I still get the update.
23. As a reader whose ticket was deleted, I want to land on the board, so that I don't see an empty page.
24. As a developer with several tabs open on the page, I want each to update and keep its own place, so that I can keep two tickets side by side.
25. As a developer returning to a tab I had left in the background, I want it up to date at once, so that I don't read old text first.

### Trusting it

26. As a developer, I want the page to say when the last update failed, so that I don't trust stale tickets.
27. As a developer, I want the last good page kept when an update fails, so that I still have something to read.
28. As a developer, I want the failure notice to go away after the next good update, so that it only shows while it's true.
29. As a developer, I want the page to keep saying how old it is and to copy the refresh command, so that I can judge it when no Claude session is running.
30. As a developer, I want never to see a half-written page, so that an update can't break the tab.
31. As a developer, I want the last of several quick changes always to reach the page, so that it doesn't settle on an older state.

### Staying out of the way

32. As a developer, I want Claude never to wait for the page, so that live updates cost me no time.
33. As a developer, I want a failed update never to interrupt Claude or fill its context, so that the board can't disturb the work.
34. As a developer, I want many quick changes to share a rewrite, so that my machine isn't kept busy.
35. As a developer, I want nothing written in a repo where I never made the page, so that the plugin leaves other repos alone.
36. As a developer, I want deleting the page to turn live updates off, so that I need no setting.
37. As a developer, I want an update never to open a browser window, so that I'm not interrupted.
38. As a developer, I want the page still to work offline from disk, with nothing sent over the network, so that my work stays on my machine.
39. As a developer, I want updates to change no ticket file and leave the git tree clean, so that watching the board never alters the work.
40. As a developer with two worktrees, I want each worktree's page to follow its own tickets, so that they don't mix.

## Implementation Decisions

- **This replaces a decision.** The `ticket-board-page` Spec put a live page, a local server and file watching out of scope. This Spec makes the page live. A server and a watcher process stay out of scope, and the old Spec stays as written.
- **Two halves.** A plugin hook keeps the file up to date; the page notices the new file and reloads.

### The hook

- **When it runs:** after each successful call to a tool that can change files (the editing tools and both shells), when the user sends a prompt, and when Claude finishes a turn. The last two also catch what the first can't see: a shell command that changed files and then failed, other tools, and edits made outside Claude.
- **It runs in the background** on every one of those events, through Claude Code's `async` command hooks, so Claude never waits.
- **It is silent.** It prints nothing and exits 0 whatever happens. Text printed by a prompt hook would go into Claude's context.
- **It is separate from the drift check.** The drift check blocks commits and fails closed; this one can never block and fails quietly. They share the hooks file and no code, and the drift check's behaviour doesn't change.
- **On and off:** it acts only when the repo has a written page. It finds the repo from the working directory in the event's input, which may be a subdirectory or a worktree. With no page, it stops without starting more processes than it needs to look.
- **Has anything changed?** It compares what the page is made from under `.scratch/` with the moment the last good write *began reading*, not when it finished; otherwise a change made during a write would be missed. A deletion or rename counts as a change. The page's own output directory doesn't.
- **Only the board script writes the page.** The hook runs it with `--html --no-open`. It restates no ticket rule and knows nothing about the page's data.
- **One rewrite at a time per repo.** A run that finds a rewrite going leaves it to finish. The run that is writing checks again afterwards and rewrites if something changed meanwhile, so the last change always lands and a burst costs at most a few rewrites.
- **A crashed rewrite can't block later ones.** Claude Code sets no time limit on a background hook and may kill one when a session ends, so the claim is a lock the system drops when the run holding it ends, however it ends, and a rewrite that hangs is given up on after 60 seconds.
- **A failed rewrite** leaves the page as it was and records the failure where the page can see it. The next check tries again. A good write, by the hook or by hand, clears it.

### The board script

- **Its arguments and printed output don't change.**
- **The page is replaced in one step**, from a complete file written beside it, so a reader gets the old page or the new one. This holds for a run by hand too, and for one by hand and one by the hook at the same time.
- **Each written page has its own version**, distinct even for two writes in the same second. The page holds it, and a small version file beside the page holds the latest one, along with whether the last update failed. The version file is written after the page, and is ignored by git as the page is.
- **A rewrite by the hook names no start Feature.** An open tab's address already says where it is.

### The page

- **How it notices:** every 2 seconds, and at once when the tab becomes visible, it loads the version file as a script. A page opened from disk can't read files any other way without a server. A prototype confirmed in Chrome that such a page sees the new version and reloads with its address intact and no errors.
- **When the version differs it reloads.** It reloads at most once for any one version, so a page and a version file that disagree can't make it loop. When the version file is missing or unreadable it does nothing, and behaves as the snapshot does today.
- **When it waits:** while a dropdown is open, and until 2 seconds after the last key typed in search. A focused search box with no typing doesn't hold it back. A held reload happens as soon as neither applies.
- **What a reload keeps**, per tab: the address (which holds filters, search and sort), the scroll position on the board, on ticket pages and on Feature pages, collapsed Features, and the focused ticket row or search box. Today only the address and the board's scroll position survive a reload; ticket and Feature pages go back to the top.
- **Following a link still starts at the top of the page.** Only a reload restores the place.
- **An address naming something that has gone** shows the board, as today.
- **Failure notice:** "Last update failed", as text beside the page's age and the button that copies the refresh command. It appears without a reload, and goes once an update succeeds.
- **The age stays.** The page can't tell "nothing changed" from "no Claude session is running", so it goes on saying when it was written.

### Around it

- **Speed.** A change shows in about 3 to 5 seconds on the Windows laptop: about 2.7 s to write the page and up to 2 s for the tab to notice. The check that finds nothing changed takes about 0.2 s. The number of processes the hook and the board script start stays bounded and doesn't grow with tickets or Features. The page's limits from the `ticket-board-page` Spec (300 ms to load and 50 ms to respond, with 500 tickets) still hold.
- **Runtime.** Bash, git, coreutils and the perl that ships with Git Bash, as for the rest of the plugin.
- **README.** The page's section stops calling it a snapshot and says what updates it, when the developer's own edits show, and how to turn it off. The skill's prompt stays a thin relay.
- **Workflow doc.** Describes the new suite and the browser check's new group.
- **Glossary and ADR.** No change. "Ticket board" means what it did, and every decision here is cheap to reverse.
- **Requirements.** None change: this repo has no Requirements files.
- **Plugin version.** A minor bump in its own commit.

## Testing Decisions

- **What makes a good test:** it does what Claude Code, a developer or a browser does, and checks what they would get: the page's data, what the tab shows, what was printed. It never checks how the hook takes turns or what its working files are called.
- **Seam 1, new: the hook at its command line.** One new suite feeds the hook an event's JSON on stdin in a scratch repo, as the drift check's suite does, then reads the page's data. Cases:
  - A ticket added, changed, renamed and deleted; a Spec changed; a new Feature.
  - Each kind of event, from the repo root, a subdirectory and a worktree, and with a space in the repo's path.
  - Nothing changed: the page isn't rewritten. No page: nothing is written, in a repo with tickets that would otherwise have been.
  - A change made during a rewrite reaches the page, and several runs at once end with the latest state.
  - A claim left by a dead run doesn't stop the next one.
  - A failing rewrite keeps the old page, records the failure, prints nothing and exits 0; the next good one clears it.
  - The opener is never run (a stub on `PATH` stands in for it), no ticket file changes, and the tree stays clean.
- **Seam 2, existing: the board script's command line.** New cases: two writes in a row have different versions, the version file matches the page, and a run that fails partway leaves the old page whole.
- **Seam 3, existing: the written page in a real browser**, in the hand-run browser check. A new group covers:
  - reloading after a rewrite, on the board, a ticket page and a Feature page, with each thing listed as kept
  - waiting for typing and for an open dropdown, then reloading
  - a deleted ticket landing on the board, and a link still opening at the top
  - no reload loop when the page and the version file disagree, and no harm when the file is missing
  - the failure notice appearing and going
- **The check that the page makes no network requests** changes to allow the page's own version file, loaded from disk, and nothing else.
- **Process-count guard:** the existing suite gains the hook, both when nothing changed and when it rewrites, with a fixed bound at 25 and 50 tickets.
- **By hand, recorded on the ticket:** in a real Claude Code session, that the plugin's hook runs in the background, that Claude doesn't wait for it, that a subagent's edit shows, and the time from a change to the tab showing it.
- **Prior art:** the drift check's suite and the script that feeds it one event; the ticket board suite's page-data cases and stub opener; the process-count suite's shim; the browser check's address and Back groups.

## Out of Scope

- Picking up the developer's own edits at once. Claude Code's `FileChanged` hook might do it, but it watches a list of named files, and its docs don't say whether it sees new ones. It can be added later as one more event.
- A watcher process, a local server, or a `--live` flag.
- Updates while no Claude session is running in the repo.
- Editing tickets from the page.
- Showing what changed, a history, or notifications.
- Updating only the changed part of the page instead of reloading it.
- Making the board script faster (see Further Notes).

## Further Notes

- **Prove the hook first.** Claude Code's docs describe `async` for command hooks and say plugin hooks merge with the user's, but don't say outright that a plugin's hook can be `async`. The first ticket should show it in a real session before anything is built on it. If it can't, the hook has to detach the rewrite itself.
- **Profiling is its own ticket and blocks nothing.** Of the 2.7 s to write the page (the median of seven runs, 2.3 to 2.9 s, with 71 tickets on the Windows laptop), about 2.1 s is also spent by the terminal board with no page. Nobody has profiled where it goes.
- **Existing pages.** A repo that already has a page goes live at the first change after the plugin is updated. A tab open on the old page can't know, and needs one reload by hand.
- **`claude -p`** kills background hooks when it exits, so its last change may not reach the page until the next check.
- The prototype was a throwaway page in Chrome only. Other browsers haven't been tried.
