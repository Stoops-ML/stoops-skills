# 01: Share the ticket parsing

**What to build:** The code that reads a ticket's status, its blockers, its number, whether it is an Open ticket, and which ticket is the frontier moves out of the `/whats-next` facts script into one shared file that the facts script loads. This is the prefactor the board builds on. `/whats-next` behaves exactly as before.

Spec: `.scratch/ticket-board/spec.md` (Implementation Decisions: Shared parsing; user stories 40, 41).

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] The status, blockers, number, open-state and frontier functions live in one shared file, and the `whats-next` facts script loads it instead of defining them
- [ ] The facts script's output is unchanged, and the `/whats-next` decision table is untouched (checked by `bash tests/whats-next-facts.test.sh` passing without edits)
- [ ] The shared file is covered by the pre-commit syntax check (`bash -n`)
