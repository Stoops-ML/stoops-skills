# 02: "Specs and maps" page

**What to build:** A "Specs and maps" link under "All tickets" opens a page listing every Feature that has a Spec or a map, so that each document can be reached from one place, including those of Completed features and of Features without tickets. See stories 38 to 40 of the Spec.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

Each criterion is checked by the browser check (`tests/page-check.sh`) unless it says otherwise.

- [x] The link is under "All tickets", is marked as current while its page shows, and the page has its own address.
- [x] The page lists, in name order, every Feature with a Spec or map, and no other. Each entry shows the Feature's ticket counts or its note, and a link to each of its documents that opens that document.
- [x] Completed features and Features without tickets are listed.
- [x] A reload stays on the page and keeps the scroll position, and Back from a document returns to it.
- [x] A repo with no Spec or map says so on the page.
- [x] The page doesn't scroll sideways at 400 px.
- [x] The README's section on the page matches.
- [x] `bash tests/page-check.sh` passes, with the result recorded on this ticket.

## Comments

Built 2026-12-28 on `ticket/02-specs-maps`. The page's address is `#/docs`; its cases are the browser check's `docs` group. "README matches" was checked by reading.

- `bash tests/all.sh --since a2886e4`: 5 of 10 suites selected, all passed.
- `bash tests/page-check.sh`, whole run, with other agents' tests running: every group passed except five `speed` time limits (load 499 ms, reload 419 ms, filter 64 ms, first search 82 ms, first ticket 68 ms).
- `speed` rerun, alternating with the base page (a2886e4): the base page failed by the same amounts when the machine was busy. In the best of the runs this page was within every limit (291, 244, 33, 42, 33, 10 ms). Both ranged over the same times, so the failures are load, not this change. Worth one run on an idle machine.
- After merging `feat/ticket-board-watch` (with 01, 04, 05): `bash tests/page-check.sh` passed in full, `speed` included (268, 193, 29, 46, 31, 9 ms), and `bash tests/all.sh --since a2886e4` passed (6 suites). This supersedes the `speed` failures above.
