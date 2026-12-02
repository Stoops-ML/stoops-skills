# 05: The page: filters and chart

**What to build:** The HTML page becomes the explorable view. It filters by feature, ticket status, type and blocked or free, and searches by title. A stacked bar chart shows ticket statuses per feature, with a headline count of open against resolved. Every status carries a text label as well as a colour, the colours stay distinguishable in light and dark, and the page follows the viewer's colour scheme. Chart and layout follow the `dataviz` guidance.

Spec: `.scratch/ticket-board/spec.md` (Implementation Decisions: HTML output; user stories 23–31).

**Blocked by:** 04 (`--html` writes the data page)

**Status:** ready-for-agent

All criteria here except the last are manual: the page's behaviour has no mechanical form. Tick a box only after the page was opened in a browser and tried, and say in the trial notes that it was.

- [ ] Each filter (feature, status, type, blocked or free) narrows the list, and they combine
- [ ] Title search narrows the list
- [ ] The chart shows a stacked bar of statuses per feature and a headline of open against resolved
- [ ] Every status has a text label, so colour is never the only cue
- [ ] Light and dark schemes are both readable and the page follows the viewer's setting
- [ ] `bash tests/ticket-board.test.sh` still passes
