# 01: Prove a plugin's hook can run in the background

**What to build:** An answer, from a real Claude Code session, to whether the live page can rely on a plugin's own hook running in the background. Claude Code's docs describe `async` for command hooks and say plugin hooks merge with the user's, but don't say outright that the two work together. Use a throwaway plugin outside this repo, loaded with `--plugin-dir`, whose hook waits a few seconds and then logs the event it was given and the time. Nothing in the shipped plugin changes. See the spec's "The hook" and "Prove the hook first".

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] Recorded under `## Comments`, with the Claude Code version and the log lines that show it, for a hook in a plugin's own hooks file (manual):
  - [x] whether `async` runs it in the background after a tool call, when a prompt is sent and when Claude finishes a turn
  - [x] whether Claude goes on without waiting: the next tool call starts before the slow hook ends
  - [x] whether an edit made by a subagent triggers it, and which working directory the event names
  - [x] whether a silent run leaves anything in the terminal or in Claude's context
  - [x] whether several tool calls in quick succession give several runs at once
  - [x] what happens to a run still going when an interactive session is closed, and when `claude -p` exits
- [x] The comments end with a decision ticket 04 can follow: use `async`, or, if it doesn't work, how the hook detaches the rewrite itself, tried in the same way
- [x] If the finding contradicts the spec, the spec's hook decisions are corrected in the same commit

A nested Claude Code session needs the user's approval. If it can't be run, set `Status: ready-for-human` and end the comments with the exact commands to run and what to look for.

## Comments

Tried on 2026-12-24 with Claude Code 2.1.358 on the Windows 11 laptop, model Haiku 5.5, with the user's approval for the nested sessions. The throwaway plugin `async-probe` was loaded with `--plugin-dir`. Its own `hooks/hooks.json` had `"async": true` command hooks on `PostToolUse` (`Write|Edit|MultiEdit|NotebookEdit|Bash|PowerShell`), `UserPromptSubmit` and `Stop`. Each logged START, stayed alive for 15 s with a tick logged every second, logged END, printed nothing and exited 0. An ordinary (not async) `PreToolUse` hook logged when each tool call started. The repo's path had a space in it. Four sessions: two with `claude -p`, and two interactive ones in a pseudo-terminal, one closed with `/exit` and one by closing the pseudo-terminal and killing the `claude` process. The user's own settings and hooks were left out (`--setting-sources project`). Only `Write` and `Bash` calls were made: `Edit`, `MultiEdit`, `NotebookEdit` and `PowerShell` were in the matcher but never fired.

In the log lines below, the number is the run's process, and paths are shortened. Times ending in `Z` are UTC; the others are local, two hours ahead.

**`async` works from a plugin's hooks file, on all three events.** From the debug log:

```
Hooks: UserPromptSubmit [… probe.sh" 15] (plugin async-probe@inline) moved to the background (26ms)
Hooks: PostToolUse:Write [… probe.sh" 15] (plugin async-probe@inline) moved to the background (8ms)
Hooks: Stop [… probe.sh" 15] (plugin async-probe@inline) moved to the background (11ms)
```

**Claude doesn't wait, and quick calls give several runs at once.** Four `Write` calls asked for in one message: each next call starts while the earlier slow runs are going. At 21:33:48 six runs were alive together: these four, the prompt's (2055, 21:33:35.956 to 21:33:53.065) and a subagent's (2312, 21:33:47.522 to 21:34:04.382). Nothing merges or drops runs, so ticket 05 has to.

```
21:33:38.905 START 2096 PostToolUse Write
21:33:38.992 START 2097 PreToolUse Write
21:33:40.117 START 2137 PostToolUse Write
21:33:40.146 START 2138 PreToolUse Write
21:33:41.344 START 2186 PostToolUse Write
21:33:41.422 START 2188 PreToolUse Write
21:33:42.410 START 2233 PostToolUse Write
21:33:55.909 END 2096 PostToolUse Write
```

**A subagent's edit triggers it.** The event's `cwd` is the directory the subagent works in, and the event also has `agent_id` and `agent_type`. A subagent with `isolation: worktree` names its worktree, not the main checkout. After `cd sub` in a Bash call, that call's event and the later ones, a subagent's included, name `sub`.

```
21:32:00.868 START 381 PostToolUse Bash  cwd=…\try repo\sub
21:32:04.849 START 450 PostToolUse Write agent_type=general-purpose cwd=…\try repo\sub
21:33:47.522 START 2312 PostToolUse Write agent_type=general-purpose cwd=…\try repo\.claude\worktrees\agent-a0b215d6fa7955051
```

`Stop` can fire while a background subagent is still working (its input lists the subagent under `background_tasks`). The subagent's successful edits trigger the hook themselves, and when it finished, `UserPromptSubmit` and a second `Stop` fired in the main session with no prompt from the user. Not tried: a subagent's shell command that changes files and then fails. In a worktree of its own, that change would probably wait for a later event there, since the prompt and `Stop` events name the main session's directory.

**A silent run leaves nothing.** The interactive screen was the same while the runs were going and after they ended, with no line about hooks. The debug log says `async_hook_14068 (PostToolUse:Write) produced no response payload — skipping attachment`, and none of the requests sent to Claude recorded in the transcript names the hook. The transcript file does keep a `stop_hook_summary` record, which isn't sent. Verbose mode wasn't tried; the docs say it shows completion notices.

**When an interactive session closes, the runs finish**, both ways of closing:

```
21:36:13.404 START 3013 Stop
21:36:15.507 closing: exit
21:36:17.108 closed, alive=False
21:36:30.324 END 3013 Stop

21:37:16.851 START 3419 Stop
21:37:19.004 closing: kill
21:37:19.206 closed, alive=False
21:37:33.673 END 3419 Stop
```

Clicking a real terminal window's close button wasn't tried, nor was macOS or Linux.

**When `claude -p` exits, it kills them.** The stream reports each as `"exit_code":1,"outcome":"cancelled"`, and their one-second ticks stop with no END. In both sessions the last `Stop` run was started 0.1 to 0.2 s before the kill and never got as far as its first log line. From the first:

```
19:32:06.688Z hook_started Stop
19:32:06.867Z hook_response Stop "outcome":"cancelled"
```

This matches the docs (https://code.claude.com/docs/en/hooks): "Claude Code kills any async hook still running at teardown", and work that must outlive a `claude -p` session needs a detached process.

**Decision for ticket 04: use `async`.** Register the hook in the plugin's `hooks/hooks.json` with `"type": "command"`, `"shell": "bash"` and `"async": true` on `PostToolUse` (the editing tools and both shells), `UserPromptSubmit` and `Stop`. Don't detach the rewrite.

- Take the repo from the event's `cwd`, not from the hook process's own directory.
- Changes made at the end of a `claude -p` run may not reach the page until the next check in that repo. This is accepted: the page is a view for someone at work, the next prompt catches up, and detaching would add a process that outlives its session. The spec's Further Notes already say so, and nothing found here contradicts the spec, so it is unchanged.
- A run can be killed at any point, so ticket 05's claim must expire, as the spec already says.
- The debug log registers each run `with timeout 600000ms`, but the docs say Claude Code doesn't enforce a timeout on a background hook, as the spec has it. No run here was long enough to test that, so the hook needs its own limit.
