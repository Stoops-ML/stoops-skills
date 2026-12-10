# 09: Show a resolved Spec with no tickets as done

**What to build:** The board labels every feature that has a `spec.md` and no tickets `(spec, no tickets yet)` (`board.sh` line 112). A Spec worked without tickets is closed by setting `Status: resolved` on `spec.md` itself (`docs/agents/workflow.md`, "`/implement` then review", step 6), but the board never reads that line. So a finished feature looks like work still waiting to be broken down, which goes against user story 19 ("so that I can see work that has not been broken down"). Seen in this repo: `conform-adrs` (resolved in `05ee617`) shows `(spec, no tickets yet)` in both the default view and `--all`.

Read the Spec's status with `status_of` from `lib/tickets.sh`. When it is `resolved` or `wontfix`, label the feature `(spec resolved, no tickets)` or `(spec wontfix, no tickets)` instead. The feature stays listed in both views, as a feature whose tickets are all closed is still listed with `(no open tickets)`. A Spec with any other status, or with no `Status:` line, keeps `(spec, no tickets yet)`. The page shows the note it is given, so it picks up the new label through the data's `note` field with no change to `page.html`.

Out of scope: a feature that has tickets (its Spec's status is ignored, as now), and `map.md` features (their note stays `(map, no tickets yet)`).

Found while asking what `conform-adrs` still needed (2026-12-06).

**Blocked by:** none

**Status:** resolved

- [x] A feature whose `spec.md` says `Status: resolved` and which has no tickets is listed with `(spec resolved, no tickets)`, in the default view, with `--all`, and when named. Checked by new cases in the `kinds` section of `tests/ticket-board.test.sh`, for both the plain `Status:` and the bold `**Status:**` forms
- [x] `Status: wontfix` gives `(spec wontfix, no tickets)` (a new case in the same section)
- [x] A Spec with no `Status:` line, or another status such as `ready-for-agent`, still shows `(spec, no tickets yet)`: the existing `empty` and `kinds` cases pass unedited, plus a new case for a `ready-for-agent` Spec
- [x] A resolved Spec in a feature that has tickets changes nothing: the feature's tickets are listed as before (a new case)
- [x] The page's data carries the new note: a new case in the `html` section compares the feature's `"note"` to `"spec resolved, no tickets"`
- [x] The header comment of `board.sh` describes the new note
- [x] In this repo, `bash skills/ticket-board/board.sh` shows `conform-adrs` with `(spec resolved, no tickets)` (manual)
- [x] `bash tests/ticket-board.test.sh` passes

## Notes

- `board.sh` reads a Spec's own `Status:` with `status_of` only when the feature has no tickets; `resolved` and `wontfix` give `spec <status>, no tickets`, anything else (or no line) keeps `spec, no tickets yet`. The page gets the note through `record F` unchanged; `page.html` is untouched.
- Tests: a new repo `kinds-closed` in the `kinds` section (so the existing `kinds` and `empty` cases run unedited) with a plain `Status: resolved` Spec, a bold `**Status:** resolved` Spec (checked by name, since `order` matches the first note line), a `wontfix` Spec, a `ready-for-agent` Spec, and a resolved Spec with a ticket; the resolved note is checked in the default view, with `--all` and named. A new repo `html-closed` in the `html` section checks the feature's `"note"` in the page data. The new cases failed before the change.
- In this repo, `bash skills/ticket-board/board.sh` now shows `conform-adrs` with `(spec resolved, no tickets)`.
- Full suite (`bash tests/all.sh`): every suite passed; `drift-check.test.sh` 168 passed, `ticket-board.test.sh` 76 cases in 620 s, existing cases unedited.
- Review (`/code-review 660a869`, Standards and Spec sub-agents): nothing missing and no scope creep. In the follow-up commit, the closed check calls `is_open` from `lib/tickets.sh` instead of restating `resolved|wontfix` (`CODING_STANDARDS.md`, shared rules live in `lib/`), the header comment is re-wrapped to its 80 columns, and a new case checks a resolved Spec with tickets prints no note (`kinds`, `empty` and `html` sections re-run: 32 passed). Left as is: the bold `**Status:**` form is checked only when named, since `order` matches the first note line and `status_of` reads both forms with the same code.
