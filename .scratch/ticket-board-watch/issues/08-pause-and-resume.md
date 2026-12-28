# 08: Pause and resume

**What to build:** A button in the page pauses the watcher and resumes it, so that hand edits can be held back while they are being made. See stories 14 to 17 of the Spec.

**Blocked by:** 07

**Status:** resolved

Watcher criteria are checked by `tests/board-watch.test.sh`, page criteria by the browser check.

- [ ] While watching, the page has a Pause button. Paused, it reads "Paused: Claude's edits still update" with a Resume button. With no watcher there is no button.
- [ ] While paused, hand edits don't rewrite the page; the refresh hook still does.
- [ ] Resuming brings in what changed while paused.
- [ ] A reload keeps the paused state, and every open tab shows it.
- [ ] A paused watcher still ends when the check-ins stop.
- [ ] `bash tests/page-check.sh` passes, with the result recorded on this ticket.

## Comments

Resolved at the developer's request on 2026-12-28. **Not built:** nothing in this ticket is implemented.
