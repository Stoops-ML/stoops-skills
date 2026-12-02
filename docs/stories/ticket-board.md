Spec: .scratch/ticket-board/spec.md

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
