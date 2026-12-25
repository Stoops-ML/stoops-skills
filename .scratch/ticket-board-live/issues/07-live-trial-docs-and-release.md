# 07: Live trial, docs and release

**What to build:** The live page tried from end to end in a real Claude Code session with this plugin loaded, and the docs and version that go with it. A reader of the README learns that the page follows the tickets, what updates it, when their own edits show, and how to turn it off. See the spec's "Around it" and its by-hand checks.

**Blocked by:** 03 (a reload keeps your place), 06 (the page says when an update failed)

**Status:** resolved

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] In a scratch repo with the page open and the plugin loaded from this branch, with each result in the comments (manual):
  - [x] Claude changes a ticket's status, and the open tab shows it while the turn is still going
  - [x] a subagent's edit shows
  - [x] a ticket edited by hand shows after the next prompt
  - [x] Claude doesn't wait for a rewrite, and nothing about it appears in the terminal
  - [x] the time from a change to the tab showing it, over at least five changes (3 to 5 s expected on the Windows laptop)
  - [x] after the page is deleted, a ticket change doesn't bring it back
- [x] The README's page section no longer calls the page a snapshot. It says what updates it, when the user's own edits show, that it updates only while Claude Code is in use in the repo, how to turn it off, what "Last update failed" means, and that a tab opened before the plugin was updated needs one reload
- [x] The README tells the reader that the plugin ships this second hook, that it never blocks anything, and the Claude Code version it needs if that differs from today's
- [x] The `ticket-board` skill's description and the board script's header match what the page now does; the skill stays a thin relay
- [x] `bash tests/ticket-board.test.sh readme` passes
- [x] The workflow doc covers the hook's suite, the browser check's new group and how to repeat the trial above
- [x] `bash tests/all.sh` passes in full, with the time and the `drift-check.test.sh` pass count in the comments
- [x] `bash tests/page-check.sh` passes in full
- [x] A minor plugin version bump, in its own commit that touches only the plugin manifest

A nested Claude Code session needs the user's approval. If it can't be run, finish the rest, set `Status: ready-for-human` and end the comments with the exact steps to run.

## Comments

**Live trial**, on 2026-12-25, with Claude Code 2.1.358 on the Windows 11 laptop, model Haiku 5.5, with the user's approval for the nested sessions. Interactive sessions in a pseudo-terminal, with this branch and mattpocock-skills 1.3.1 loaded by `--plugin-dir` and `--setting-sources project`, in scratch repos outside this one. The page was watched in headless Chrome from before each session began. The installed plugin was 0.10.1, which has no refresh hook, and the debug log names every `board-refresh.sh` run as `stoops-skills@inline` from this checkout. All ran with `--permission-mode acceptEdits`.

- **Status change, during the turn: passed.** The tab showed `claimed` 0.8 s after the write, about 23 s before the turn ended (`sleep 20` was still to come).
- **Subagent: passed.** The tab showed the subagent's edit 1.5 s after the write, while the subagent went on to `sleep 20`. It ran as a background subagent although the prompt asked for a foreground one; the main session's `Stop` had fired before the edit and no prompt came for another 9 s, so the subagent's own call brought the rewrite. A foreground subagent wasn't tried.
- **Edit by hand: passed.** 15 s after the edit, with Claude idle, the tab still had the old title. It had the new one about 2 s after the next prompt was sent.
- **No waiting: passed.** With 84 tickets, each next tool call was made 1.0 to 1.5 s after the edit, and the page was written 3.1 to 3.5 s after it. All 14 runs of that session were `moved to the background` after 8 to 16 ms.
- **Terminal: passed, with one thing to know.** No output, no line about the hook and no notice. Claude Code's spinner does show `running PostToolUse hook` or `running UserPromptSubmit hook` as a run starts, for 17 to 31 ms (measured in a session with no hooks but the plugins'). It names nothing, and the hook can't turn it off. Verbose mode wasn't tried.
- **Time to the tab: passed.** Six title changes with 84 tickets, from the write to the tab showing it: 3.5, 4.0, 4.9, 3.6, 4.8 and 3.9 s (median 3.9). With 3 tickets, six changes took 0.9 to 2.6 s.
- **Deleted page: passed.** After `index.html` was deleted, a ticket change left it deleted, though the hook ran for that edit. `git status` showed only the changed tickets, and the page had no script errors.

Two earlier attempts ran no check: one stopped at the folder trust question, the other at the account's usage limit on its first prompt.

**Docs.** The README needs no new Claude Code version: `async` hooks are older than the 2.1.295 the drift check already asks for (the changelog has a fix for them in 2.1.23).

**Suites.** `bash tests/all.sh`: all 11 passed in 298 s (budget 300 s); `drift-check.test.sh` 198 passed. `bash tests/ticket-board.test.sh readme` passed (1 case). `bash tests/page-check.sh`: all 338 cases passed; `speed` medians: loaded in 264 ms (slowest 284, limit 300), reloaded halfway down in 204 ms, filter 33 ms, first search 46 ms, first ticket opened 33 ms, a later one 11 ms.

**Review fixes**, on 2026-12-25. The README now says that only file edits and shell commands that succeed start a rewrite, and the skill's description gives the live page its own sentence. The live trial wasn't repeated, since how the hook is registered didn't change. Suite results are in ticket 06's comments; the `speed` failures there are also on the unfixed base.
