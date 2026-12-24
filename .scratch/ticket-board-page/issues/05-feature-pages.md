# 05: Feature pages

**What to build:** Every Feature opens as its own page: its progress, all its tickets with open ones first, and its Spec and map, as tabs when it has both, with an outline of the sections beside them. The folder, the Spec and the map each show their full path with copy and VS Code icons. `/ticket-board <feature> --html` starts on that Feature's page. Links inside tickets, Specs and maps go to the right place. See the spec's decisions on the start page and links.

**Blocked by:** none

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] The page's data holds each Feature's path, its Spec and map text, and the start Feature when one was named (`tests/ticket-board.test.sh`)
- [ ] `bash tests/ticket-perf.test.sh` passes with no higher bound from this ticket, and its count doesn't grow with the number of Features
- [ ] The sidebar and the finished-Feature tiles open the Feature's page, which lists all its tickets, open first, whatever the board's filters say (the browser check)
- [ ] A Feature with both a Spec and a map has a tab for each, and the address remembers which is showing; one with only one, with neither, and with no tickets each show a sensible page (same)
- [ ] The outline lists the Spec's or map's sections, and choosing one goes to it, also when two sections have the same heading (same)
- [ ] The folder, Spec and map paths each have both icons, and the folder's VS Code icon says it opens as a workspace (same)
- [ ] A named Feature starts on its page; going to the board from there and reloading stays on the board (same)
- [ ] In a document's text, a link to a ticket, Spec or map opens its page here, a link to another file in the repo opens in VS Code, a web link opens in a new tab, and a link that leaves the repo is shown as text (same)
- [ ] Every Feature in this repo opens without a script error (same, pointed at this repo)
- [ ] The folder icon opens the folder in VS Code on Windows (manual)
- [ ] `bash tests/all.sh --since <base>` passes

## Notes

- Ticket 04 was taken off `Blocked by:`: this needs only its code, which has landed. What is left on 04 is a check of its two icons by hand.
