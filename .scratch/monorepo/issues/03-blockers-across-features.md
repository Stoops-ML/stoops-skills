# 03: Blockers across Features

**What to build:** A ticket can wait on a ticket in another Feature or Component by naming its path from the repo root on the `Blocked by:` line. The board follows it, and a blocker that points to no ticket is shown as broken and keeps blocking. See `.scratch/monorepo/spec.md`.

**Blocked by:** 01

**Status:** ready-for-agent

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] A `Blocked by:` entry is a bare number (a ticket in the same Feature) or a ticket file's path from the repo root, with or without backticks, and one line may mix both
- [x] A ticket blocked by a path stays blocked until that ticket is resolved or wontfix, and is not the frontier meanwhile
- [x] The board and the page show a cross-Feature blocker as its Component, Feature and number, and the page links to it
- [x] Digits inside a path are never read as ticket numbers, including digits in a slug
- [x] An entry that resolves to no ticket, by number or by path (a `../` path included), blocks, is shown as broken, and keeps the ticket off the frontier
- [x] Text in parentheses on the line is still ignored
- [x] The rule lives in the shared ticket library only
- [x] The ticket performance suite passes with its bounds no higher
- [x] `bash tests/page-check.sh` passes, with a case for a cross-Feature and a broken blocker (run by hand)
- [x] This repo's own tickets show no broken blocker, or each one that does is fixed
- [x] `bash tests/all.sh --since <base>` passes

## Trial notes

- Built test-first at the board script's command line (new `blockers` section in `tests/ticket-board.test.sh`, 14 cases). The browser check has a new `blockers` group.
- Entries are split at commas, after text in parentheses (nested too) is dropped. Bold, backticks and a closing full stop are trimmed, and a part that says `none` with no digit or `/` is no entry. Anything else, such as `export ticket 01` or `01 and 02`, is one broken entry.
- Page data: `blockers` holds a number for a ticket of the same Feature (also when written as a path), a path for another's, and the text as written when broken. A ticket with broken entries also has `broken`, which is absent otherwise.
- Three of this repo's tickets showed broken blockers and were fixed: conventions-friction 03, implement-spec 02, saved-user-stories 01.
- `bash tests/page-check.sh`, run while other agents were working on the laptop: the `speed` group fails five timings, and the base commit's board script and page fail the same five with almost the same medians. The first full run also failed two `upnext` cases from this work; after the fix `upnext`, `blockers`, `ticket` and `flags` pass, and every other group but `speed` passed in that full run. The box stays open until `bash tests/page-check.sh speed` passes on an idle machine.
- `bash tests/all.sh --since df3d467`: all 6 selected suites pass (290 s, over the 120 s budget with other agents running).
- Ticket 12, on b4cbcf7 with no other agents running: the full `bash tests/page-check.sh`, every group including `blockers` and `speed`, ended `all passed`. The box is ticked on this run.
