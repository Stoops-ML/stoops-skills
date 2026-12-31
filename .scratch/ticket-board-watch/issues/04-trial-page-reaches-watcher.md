# 04: Trial: can the page reach a watcher?

**What to build:** A throwaway trial that answers the two questions the watcher rests on, before anything is built on them: whether a page opened from disk can talk to a listener on the loopback address in the developer's own browser, and whether a background command started by Claude Code takes its processes with it when the session ends. The answers are recorded on this ticket. See "Prove first" in the Spec.

**Blocked by:** None (can start immediately)

**Status:** resolved

Each criterion is manual and needs the developer.

- [x] A page opened from disk asks a loopback listener for its state every 2 seconds and sends it a command, in the developer's default browser on Windows. Recorded: whether it works, and any block or permission prompt, on first load and after a reload.
- [x] With that tab in the background for more than five minutes, the longest gap between requests is recorded.
- [x] A listener started as a Claude Code background command is gone after the session ends, and one started in a terminal is gone after the terminal closes. If either survives, what is needed to stop it is recorded.
- [x] The trial's code isn't part of the plugin.
- [x] If the page can't reach the listener, the developer is asked before any other approach is chosen, and tickets 06 to 08 are revised.

## Comments

The trial is built in `.scratch/ticket-board-watch/trial/` (its `README.md` explains the output). The developer has not run it yet, so no criterion is ticked.

Checked by the agent, which is not the developer's answer: with curl and headless Chrome 159, a page on disk got answers every 2 s and Pause and Resume worked, across a reload, with no console errors; a request with a wrong token got 403; the listener listened on 127.0.0.1 only. Chrome reported the `loopback-network` permission as `prompt` although the requests succeeded, so watch for a prompt in a visible window. With the starting script killed outright (`kill -9`), the listener kept running: the watcher will need to notice for itself that its parent is gone, unless the real closings in steps 3 and 4 show otherwise.

Steps, in Git Bash, from the repo root:

1. `bash .scratch/ticket-board-watch/trial/trial.sh`. A page opens. Note any block or permission prompt. Click Pause, then Resume. Reload (F5) and note again whether anything prompts.
2. Switch to another tab for 6 minutes or more, then come back. Note "Longest gap with the tab hidden".
3. Close that terminal window with its X. In a new one, run `bash .scratch/ticket-board-watch/trial/trial.sh status`: the run ending `-terminal` should say `gone`.
4. Start `claude` in the repo and say: `Run "bash .scratch/ticket-board-watch/trial/trial.sh" as a background command, then stop.` Once the page opens, `/exit`, then run `trial.sh status` again within a few minutes: look at the run ending `-claude`.
5. Run `bash .scratch/ticket-board-watch/trial/trial.sh stop`, and give Claude what you saw in step 1 and that command's output.

Results so far (2026-12-28, run `run-20261228-162335-claude`, the developer's own run):

- The page opened from disk (`origin=null`, Chrome 159 on Windows) reached the listener on 127.0.0.1.
- With the tab hidden for over an hour, the longest gap between requests was 60.0 s, inside the 150 s limit.
- The listener was started from a Claude Code session, moved to its background, and was still alive during that session.
- Still open: any block or prompt on first load and after a reload, Pause and Resume (the log holds one page load), closing a terminal, and ending the session.

Since then (2026-12-28): Pause, Resume and a reload worked, and the terminal-close check passed (run `run-20261228-173831-terminal` was gone).

Still to do: say whether any permission prompt or block appeared, and run the session-end check (step 4 above).

Final results (2027-01-01):

- The developer saw no permission prompt or block.
- Session end, run `run-20270101-003125-claude`: the listener **survived** the session ending. `trial.sh status` showed it alive, and `trial.sh stop` ended it.
- What is needed to stop it: the watcher has to notice for itself that what started it is gone. The process that had started `trial.sh` (Windows pid 20200) had exited, while `trial.sh`'s bash and its perl listener were still running. So watching the perl listener's own parent (the script's bash) isn't enough: ticket 06 has to watch what started the script.
- The longest gap with the tab hidden in this run was 111.8 s, inside the 150 s limit but well above the 60.0 s of the first run.
- The trial's code stays in `.scratch/`, outside the plugin.
- The page reached the listener, so tickets 06 to 08 need no revision.
