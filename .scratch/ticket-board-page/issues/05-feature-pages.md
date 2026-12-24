# 05: Feature pages

**What to build:** Every Feature opens as its own page: its progress, all its tickets with open ones first, and its Spec and map, as tabs when it has both, with an outline of the sections beside them. The folder, the Spec and the map each show their full path with copy and VS Code icons. `/ticket-board <feature> --html` starts on that Feature's page. Links inside tickets, Specs and maps go to the right place. See the spec's decisions on the start page and links.

**Blocked by:** none

**Status:** resolved

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] The page's data holds each Feature's path, its Spec and map text, and the start Feature when one was named (`tests/ticket-board.test.sh`)
- [x] `bash tests/ticket-perf.test.sh` passes with no higher bound from this ticket, and its count doesn't grow with the number of Features
- [x] The sidebar and the finished-Feature tiles open the Feature's page, which lists all its tickets, open first, whatever the board's filters say (the browser check)
- [x] A Feature with both a Spec and a map has a tab for each, and the address remembers which is showing; one with only one, with neither, and with no tickets each show a sensible page (same)
- [x] The outline lists the Spec's or map's sections, and choosing one goes to it, also when two sections have the same heading (same)
- [x] The folder, Spec and map paths each have both icons, and the folder's VS Code icon says it opens as a workspace (same)
- [x] A named Feature starts on its page; going to the board from there and reloading stays on the board (same)
- [x] In a document's text, a link to a ticket, Spec or map opens its page here, a link to another file in the repo opens in VS Code, a web link opens in a new tab, and a link that leaves the repo is shown as text (same)
- [x] Every Feature in this repo opens without a script error (same, pointed at this repo)
- [x] The folder icon opens the folder in VS Code on Windows (manual)
- [x] `bash tests/all.sh --since <base>` passes

## Notes

- Ticket 04 was taken off `Blocked by:`: this needs only its code, which has landed. What is left on 04 is a check of its two icons by hand.
- **Results (2026-12-24).** `bash tests/page-check.sh`: all passed (500 tickets: loaded in 294 ms, slowest 314 ms; filter applied in 33 ms; ticket opened in 46 ms, slowest 60 ms). `bash tests/all.sh`, the full run, which includes everything `--since aa2ec29` would select: all passed in 1281 s, far over the 300 s budget on a slow laptop; `drift-check.test.sh` 198 passed.
- `ticket-perf.test.sh` passed with its bounds unchanged. It now adds Spec-only Features as the size grows (7 and 12 Features), so a process start per Feature fails it.
- **Time to write the page** in this repo with `--no-open`, five runs each, alternating: median 3.71 s, against 3.52 s for `aa2ec29`. The Spec and map texts are now read too. Ticket 08 owns the limit.
- The sidebar no longer filters the board to one Feature; it opens the Feature's page. The Feature filter still does the first.
- A ticket page's breadcrumb now links its Feature.
- A Spec or map is shown whole, its title and `Status:` line included, since the Feature page shows neither elsewhere. The outline leaves the title out.
- **Looks.** Checked by Claude from headless Chrome screenshots of this repo's pages: light and dark at 1280 px, light at 400 px.
- **After review.** Choosing the showing Feature in the sidebar now goes to the top of its page, not to its tabs. The "no document" case now also checks that the page rendered. After the fixes, `bash tests/page-check.sh` passed (500 tickets: loaded in 247 ms, slowest 398 ms; filter applied in 37 ms; ticket opened in 46 ms, slowest 78 ms) and `bash tests/all.sh --since 6918660` passed.
- Left as they are, neither asked for here: a link to a section (`#notes`) shows as written, and `spec.md#part` opens the Spec at its top; Back to a Feature page from a ticket starts at the top.

## To check by hand

1. Run `bash skills/ticket-board/board.sh --html ticket-board-page` in this repo: the page should open on that Feature.
2. Press the `< >` icon beside the folder path (the first of the two) and allow the browser to open VS Code: VS Code should open that folder.

If it does, tick the folder icon's box and set `Status: resolved`.

**Checked by hand (2026-12-24).** The user reported that the folder icon opens the folder in VS Code.
