# 04: Trial: can the page reach a watcher?

**What to build:** A throwaway trial that answers the two questions the watcher rests on, before anything is built on them: whether a page opened from disk can talk to a listener on the loopback address in the developer's own browser, and whether a background command started by Claude Code takes its processes with it when the session ends. The answers are recorded on this ticket. See "Prove first" in the Spec.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

Each criterion is manual and needs the developer.

- [ ] A page opened from disk asks a loopback listener for its state every 2 seconds and sends it a command, in the developer's default browser on Windows. Recorded: whether it works, and any block or permission prompt, on first load and after a reload.
- [ ] With that tab in the background for more than five minutes, the longest gap between requests is recorded.
- [ ] A listener started as a Claude Code background command is gone after the session ends, and one started in a terminal is gone after the terminal closes. If either survives, what is needed to stop it is recorded.
- [ ] The trial's code isn't part of the plugin.
- [ ] If the page can't reach the listener, the developer is asked before any other approach is chosen, and tickets 06 to 08 are revised.
