# 01: Share the ticket parsing

**What to build:** The code that reads a ticket's status, its blockers, its number, whether it is an Open ticket, and which ticket is the frontier moves out of the `/whats-next` facts script into one shared file that the facts script loads. This is the prefactor the board builds on. `/whats-next` behaves exactly as before.

Spec: `.scratch/ticket-board/spec.md` (Implementation Decisions: Shared parsing; user stories 40, 41).

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [x] The status, blockers, number, open-state and frontier functions live in one shared file, and the `whats-next` facts script loads it instead of defining them
- [x] The facts script's output is unchanged, and the `/whats-next` decision table is untouched (checked by `bash tests/whats-next-facts.test.sh` passing without edits)
- [x] The shared file is covered by the pre-commit syntax check (`bash -n`)

## Notes

The five functions moved verbatim to `lib/tickets.sh` at the plugin root, since both `skills/whats-next/` and the board's skill load them. `facts.sh` sources it through its own path (`${BASH_SOURCE[0]}`) before it `cd`s into the target repo, so it works from any working directory; checked by running it from the parent directory with a relative path. `bash tests/whats-next-facts.test.sh` passes, and the file is unedited. `facts.sh` on this repo prints the same lines before and after (diffed against a run with the change stashed). The pre-commit hook now checks `lib/*.sh`; a scratch copy with a broken `lib/bad.sh` exits 2 with the syntax error. No new test: this is a pure extraction, and the existing facts test is the regression check the spec names. `/whats-next`'s SKILL.md and decision table are untouched.
