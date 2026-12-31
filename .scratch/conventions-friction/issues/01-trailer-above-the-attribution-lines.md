# 01: Accept a Requirements trailer above the attribution lines

**What to build:** A commit whose `Requirements:` trailer stands in a paragraph of its own, with the attribution trailers in the next one, is read as carrying the trailer. Today it is denied with message 4:

```
Give the parameter key one owner (ticket 01)

Requirements: unchanged (rsk) — selection reads keys through the key module as before

Co-Authored-By: Claude <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_…
```

Claude Code tells Claude to end a message with its attribution lines, and rule 5 tells it to end with the `Requirements:` trailer, so a blank line between the two is ordinary work. Under `docs/adr/0003-drift-check-is-a-reminder.md` that makes the denial a defect. It cost a denied commit in TAVAI on 2026-12-31.

The check reads the trailer from the message's *closing paragraphs*: the unbroken run of paragraphs at the end of the message, never the subject, in which every line is a trailer or a folded continuation of one. A paragraph holding prose ends the run, so a mention in the body still doesn't count.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [x] `Requirements: unchanged`, with and without an Area, and `Requirements: restored` are each accepted in any closing paragraph, from Bash and from PowerShell
- [x] Trailers for several Areas count together when they are split over closing paragraphs
- [x] Still denied: a trailer with a prose paragraph after it, one in a paragraph that also holds prose, one that is only the subject, and an `unchanged` reason of under three words
- [x] `--trailer` values still join the last paragraph as git puts them there, and count
- [x] The existing case "the multi-line form with the trailer outside the final block is denied" is changed to expect the commit to pass, since it is this very form; a prose paragraph after the trailer has a case that is denied
- [x] The two deny messages, rule 5 and the comments describe what is now accepted wherever they say "final trailer block". If the installed rule's text changes, the format version is bumped
- [x] `tests/drift-check.test.sh` passes

## Notes

- Rule 5 is unchanged: it never says "final trailer block", and "ends with the trailer" still holds for a trailer among the closing trailers. No installed text changed, so the format version stays v13.
- Full run, `bash tests/all.sh`, on 2026-12-31: every suite passed, `drift-check.test.sh` 529 passed, 0 failed, 0 skipped (932 s, over the 300 s budget).
