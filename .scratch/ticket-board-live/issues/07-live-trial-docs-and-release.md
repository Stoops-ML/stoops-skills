# 07: Live trial, docs and release

**What to build:** The live page tried from end to end in a real Claude Code session with this plugin loaded, and the docs and version that go with it. A reader of the README learns that the page follows the tickets, what updates it, when their own edits show, and how to turn it off. See the spec's "Around it" and its by-hand checks.

**Blocked by:** 03 (a reload keeps your place), 06 (the page says when an update failed)

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] In a scratch repo with the page open and the plugin loaded from this branch, with each result in the comments (manual):
  - [ ] Claude changes a ticket's status, and the open tab shows it while the turn is still going
  - [ ] a subagent's edit shows
  - [ ] a ticket edited by hand shows after the next prompt
  - [ ] Claude doesn't wait for a rewrite, and nothing about it appears in the terminal
  - [ ] the time from a change to the tab showing it, over at least five changes (3 to 5 s expected on the Windows laptop)
  - [ ] after the page is deleted, a ticket change doesn't bring it back
- [ ] The README's page section no longer calls the page a snapshot. It says what updates it, when the user's own edits show, that it updates only while Claude Code is in use in the repo, how to turn it off, what "Last update failed" means, and that a tab opened before the plugin was updated needs one reload
- [ ] The README tells the reader that the plugin ships this second hook, that it never blocks anything, and the Claude Code version it needs if that differs from today's
- [ ] The `ticket-board` skill's description and the board script's header match what the page now does; the skill stays a thin relay
- [ ] `bash tests/ticket-board.test.sh readme` passes
- [ ] The workflow doc covers the hook's suite, the browser check's new group and how to repeat the trial above
- [ ] `bash tests/all.sh` passes in full, with the time and the `drift-check.test.sh` pass count in the comments
- [ ] `bash tests/page-check.sh` passes in full
- [ ] A minor plugin version bump, in its own commit that touches only the plugin manifest

A nested Claude Code session needs the user's approval. If it can't be run, finish the rest, set `Status: ready-for-human` and end the comments with the exact steps to run.
