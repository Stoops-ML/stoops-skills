# 09: Show a resolved Spec with no tickets as done

**What to build:** The board labels every feature that has a `spec.md` and no tickets `(spec, no tickets yet)` (`board.sh` line 112). A Spec worked without tickets is closed by setting `Status: resolved` on `spec.md` itself (`docs/agents/workflow.md`, "`/implement` then review", step 6), but the board never reads that line. So a finished feature looks like work still waiting to be broken down, which goes against user story 19 ("so that I can see work that has not been broken down"). Seen in this repo: `conform-adrs` (resolved in `05ee617`) shows `(spec, no tickets yet)` in both the default view and `--all`.

Read the Spec's status with `status_of` from `lib/tickets.sh`. When it is `resolved` or `wontfix`, label the feature `(spec resolved, no tickets)` or `(spec wontfix, no tickets)` instead. The feature stays listed in both views, as a feature whose tickets are all closed is still listed with `(no open tickets)`. A Spec with any other status, or with no `Status:` line, keeps `(spec, no tickets yet)`. The page shows the note it is given, so it picks up the new label through the data's `note` field with no change to `page.html`.

Out of scope: a feature that has tickets (its Spec's status is ignored, as now), and `map.md` features (their note stays `(map, no tickets yet)`).

Found while asking what `conform-adrs` still needed (2026-12-06).

**Blocked by:** none

**Status:** ready-for-agent

- [ ] A feature whose `spec.md` says `Status: resolved` and which has no tickets is listed with `(spec resolved, no tickets)`, in the default view, with `--all`, and when named. Checked by new cases in the `kinds` section of `tests/ticket-board.test.sh`, for both the plain `Status:` and the bold `**Status:**` forms
- [ ] `Status: wontfix` gives `(spec wontfix, no tickets)` (a new case in the same section)
- [ ] A Spec with no `Status:` line, or another status such as `ready-for-agent`, still shows `(spec, no tickets yet)`: the existing `empty` and `kinds` cases pass unedited, plus a new case for a `ready-for-agent` Spec
- [ ] A resolved Spec in a feature that has tickets changes nothing: the feature's tickets are listed as before (a new case)
- [ ] The page's data carries the new note: a new case in the `html` section compares the feature's `"note"` to `"spec resolved, no tickets"`
- [ ] The header comment of `board.sh` describes the new note
- [ ] In this repo, `bash skills/ticket-board/board.sh` shows `conform-adrs` with `(spec resolved, no tickets)` (manual)
- [ ] `bash tests/ticket-board.test.sh` passes
