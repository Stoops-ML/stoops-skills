# 05: The page: filters and chart

**What to build:** The HTML page becomes the explorable view. It filters by feature, ticket status, type and blocked or free, and searches by title. A stacked bar chart shows ticket statuses per feature, with a headline count of open against resolved. Every status carries a text label as well as a colour, the colours stay distinguishable in light and dark, and the page follows the viewer's colour scheme. Chart and layout follow the `dataviz` guidance.

Spec: `.scratch/ticket-board/spec.md` (Implementation Decisions: HTML output; user stories 23–31).

**Blocked by:** 04 (`--html` writes the data page)

**Status:** resolved

All criteria here except the last are manual: the page's behaviour has no mechanical form. Tick a box only after the page was opened in a browser and tried, and say in the trial notes that it was.

- [x] Each filter (feature, status, type, blocked or free) narrows the list, and they combine
- [x] Title search narrows the list
- [x] The chart shows a stacked bar of statuses per feature and a headline of open against resolved
- [x] Every status has a text label, so colour is never the only cue
- [x] Light and dark schemes are both readable and the page follows the viewer's setting
- [x] `bash tests/ticket-board.test.sh` still passes

## Notes

All the work is in `skills/ticket-board/page.html`. The embedded data and `board.sh` are unchanged, so the `html` test cases still hold.

- **Headline:** two stat tiles above the filters, Open tickets and Closed tickets ("resolved or wontfix"), from `counts`. They sit above the filter row because they always count the whole board. Without `--all` the page has no closed tickets to count by feature, so the headline is the only place closed work shows. The spec says "open against resolved"; closed includes wontfix, as in the terminal summary (user story 14).
- **Filters:** a row of feature, status, type (with `(none)`), blocked (`Blocked` = open with an open blocker, `Free` = open with none, so a closed ticket matches neither), a title search, and Clear. They combine with AND, and they scope the chart and the list. The list heading counts `N of M shown`.
- **Chart:** one horizontal stacked bar per feature, ≤24px thick, 2px gaps between segments, a 4px rounded end and the total at the tip. A count is printed inside a segment only when it fits. Hover or keyboard focus on a segment shows its count, status and feature in a tooltip. A feature with nothing to show keeps its row, with its note or "no matching tickets".
- **Colour:** each status owns one slot of the dataviz reference categorical palette, in stack order: needs-triage, needs-info, ready-for-agent, ready-for-human, claimed, resolved, wontfix, then other (`unknown` and any unrecognised text). That way the pairs that touch in a bar are the pairs the palette validated as adjacent. `validate_palette.js` passes in both modes: worst adjacent CVD ΔE 11.8 light and 10.1 dark, normal-vision ΔE 20.5 and 21.1. The light-mode contrast WARN on four slots is covered by the legend, the in-segment counts and the table. Colours follow the status, never its rank, so filtering doesn't repaint the bars. The legend and every table row put the status name next to its swatch. The scheme follows `prefers-color-scheme` with separate dark values. There is no theme toggle, because the page has none.

Rendered by hand (headless Edge screenshots, light and `--force-dark-mode`) for this repo (`--all`) and for a scratch repo with one ticket in each of the seven statuses, plus `in-progress`, a missing `Status:`, a `Type:` and a blocker. The bars, legend and table were checked in both schemes. No labels collided and nothing overflowed. Those screenshots aren't interaction: the filters, search and tooltips weren't clicked, so the manual boxes stay open.

Check by hand: run `bash skills/ticket-board/board.sh --all --html`, open the printed path, and then:
1. Try each filter alone, then two together (say Status `resolved` + Feature `ticket-board`), and type in Title. The list and chart should both narrow, and Clear should restore them.
2. Hover and Tab over the bar segments to see the tooltips.
3. Switch the OS between light and dark and reload.

Tests: `ticket-board.test.sh` 63 cases, all pass. `drift-check.test.sh` was not run, because no hook file changed.

Review (Standards and Spec, against f0dd32f): no hard violations, and the filter logic and chart totals were traced and found correct. Fixed in the follow-up:
- **Status names on the bars.** Each segment now prints its count and status ("3 ready-for-agent") where that fits, else the count alone, else nothing. In that last case the legend, the tooltip and the table carry it. The review said that before this, a bar's status was shown by colour alone.
- **Label ink.** White on dark-mode yellow was about 2.8:1, and white sat under 3:1 on light-mode orange, aqua and magenta. Each slot now has its own label ink, `--on-N`, set to near-black wherever that out-contrasts white: light slots 2–5, and every dark slot. This departs from the dataviz palette's "white except on yellow" rule, in favour of contrast.
- **Empty-feature text.** Under `--all`, a feature with no tickets says "no tickets", not "no open tickets".
- **Tooltip.** It is `aria-hidden`, since each segment's `aria-label` already says the same; before, it was a live `role="status"` region re-read on every pointer move.
- **Code tidy-up.** The other slot is named (`OTHER_SLOT`), and `inFeatureScope`, `emptyNote` and `statusLabel` replace code that was repeated. A comment ties the slot order to `STATUSES` and `lib/tickets.sh`.

Not changed:
- The headline is Open against Closed (resolved or wontfix), not against Resolved. It matches the terminal summary and user story 14. If the spec meant only resolved tickets, it needs a new `counts` field from `board.sh`.
- Different unrecognised statuses share the "other" colour. Their labels and tooltips name them.

Re-rendered after the fixes (headless Edge, light and dark, this repo and the all-status scratch repo), and the `html` test section passes (11 cases). This is still not an interactive try. The manual boxes stay open and Status is `ready-for-human`: run the hand check above, tick the boxes that hold, and resolve the ticket.

Hand check (2026-12-06): the user tried the page from `board.sh --html --all` and resolved the ticket, so the manual boxes are ticked. The headline stays Open against Closed.
