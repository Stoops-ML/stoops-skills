# 02: The page groups by Component

**What to build:** On the Ticket board's page, a developer can see what is left in each Component: Features are grouped by Component, and filtering, searching, the address and the Spec and map links all work by Component as well as Feature. See `.scratch/monorepo/spec.md`.

**Blocked by:** 01

**Status:** ready-for-agent

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] Features are grouped under their Component, root first, in the sidebar and the main list
- [x] A Component can be ticked or unticked as a whole, and each Feature on its own
- [x] Search matches a Component's name
- [x] Reload and Back keep the view, and an address naming an unknown Component or Feature behaves as unknown values do today
- [x] A repo with no Components shows the page as it looks today
- [x] `bash tests/page-check.sh` covers these with a repo of several Components, including a nested one and a repeated Feature name, and passes (run by hand)
- [x] `bash tests/all.sh --since <base>` passes

## Trial notes

- The page works out a Feature's Component from its directory (`path` in the page's data), so `board.sh` and the data are unchanged.
- A Component's own Features are what its heading, its checkbox and `component=` cover, as `board.sh <component>` does; a nested Component has its own heading and box.
- Under a Component's heading (sidebar and Feature filter) a Feature shows its bare name, with the full `<component>/<feature>` as its hover title or accessible name; everywhere else it keeps the full name.
- The address writes a wholly ticked Component as `component=<name>` rather than one `feature=` per Feature, so a Feature added to it later shows after the reload.
- The Specs and maps page has no headings: its entries already carry the full name, in Component order. Search also lists a matching Component's Specs and maps.
- `bash tests/page-check.sh components` passes (30 cases). The full `bash tests/page-check.sh` had 423 `ok` and 5 failures, all time bounds in the `speed` group, on a laptop busy with other agents' test runs. The `speed` group on the page at `df3d467`, run alternately with this one, gave about the same times (board load 515 ms there, 505 ms here), so the failures are the machine's load. The box stays open until it passes: run `bash tests/page-check.sh speed` on an idle machine.
- `bash tests/all.sh --since df3d467`: 5 suites selected, all pass.
- Ticket 12, on b4cbcf7 with no other agents running: the full `bash tests/page-check.sh`, every group including `speed`, ended `all passed` (434 `ok` lines, no failure). With 500 tickets the `speed` medians were: load 180 ms, reload 143 ms, filter 22 ms, first search 27 ms, first ticket 22 ms, later ticket 10 ms. Criterion 7's box is ticked on this run.
