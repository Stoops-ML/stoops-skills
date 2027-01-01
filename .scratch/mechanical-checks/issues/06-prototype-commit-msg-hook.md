# 06: Can a git `commit-msg` hook replace reading shell commands?

Status: resolved
Type: prototype

**What to build:** A throwaway `commit-msg` hook, tried in scratch repos, and a verdict on whether it can replace the command parsing.

**Blocked by:** 03, 05

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] The comments record, for each, whether it works and how it was tried: amend (git doesn't tell `commit-msg` that a commit is one), merge commits, `-a`, commits from the Bash and PowerShell tools, a repo that already has hooks or sets `core.hooksPath`, and a worktree
- [x] The comments say how the hook tells Claude's commits from yours (`CLAUDECODE=1` was seen in Claude's Bash shell; PowerShell is untried)
- [x] The comments say how a per-repo stub finds the plugin's check after a plugin update moves it
- [x] Verdict: adopt, with a follow-up Spec, only if every case above works; otherwise keep the parser

## Comments

### Verdict: keep the parser (no follow-up Spec)

Amend does not work, so the condition for adopting isn't met. A `commit-msg` hook would also open a way past the check that the parser doesn't have, `--no-verify`.

### How it was tried

On the Windows laptop, git 2.56.0.windows.4, Claude Code 2.1.358. Not tried on Linux.

- `bash .scratch/mechanical-checks/prototype/probe.sh` prints what git hands the hook for commits, amends, merges, `cherry-pick`, `revert`, `rebase`, `--no-verify` and a worktree, and compares the arguments and whole environment of a commit and an amend.
- `bash .scratch/mechanical-checks/prototype/try.sh` runs `prototype/commit-msg.sh`, which feeds this checkout's `hooks/drift-check.sh` a made-up `git commit -F <message file>`, in conformed scratch repos. Its last cases look up the installed plugin. A `WRONG` line is a case the hook gets wrong, not a broken script.
- One `git commit` through each of Claude's Bash and PowerShell tools, by hand, in a scratch repo whose hook printed `CLAUDECODE` and failed. The real check wasn't run from a tool call: the installed plugin's `PreToolUse` check would answer first.

### Each case

| Case | Works? | What was seen |
| --- | --- | --- |
| Amend | **No** | The index is compared with `HEAD`, not `HEAD`'s parent. Adding source to a commit that already has its area file is refused. Rewording with `--amend -m` and dropping the trailer passes. |
| Merge commits | Yes | `commit-msg` runs for an automatic `git merge` and for the commit that ends a conflicted one, with `MERGE_HEAD` present in both. The check passed the first and held the second to what the resolution wrote. The message file still ends in git's `# Conflicts:` lines, so the stub has to strip comment lines or a `--no-edit --trailer` commit is refused (found in review, fixed in the prototype). |
| `-a` and paths | Yes | git points `GIT_INDEX_FILE` at a temporary index, so the staged diff is what will be committed. The parser has to refuse both forms. |
| Bash and PowerShell tools | Yes | The hook ran from each, with `CLAUDECODE=1`. |
| Repo with a hook or `core.hooksPath` | Only with git 2.54+ | A stub in `.git/hooks` is silently ignored when `core.hooksPath` is set, and writing into the hooks folder means editing or replacing what is there. A config-based hook (`hook.<name>.event = commit-msg`, `hook.<name>.command`) ran beside an existing hook, both under `core.hooksPath` and in `.git/hooks`, and either one failing stopped the commit. 2.54 is the first release with these (its release notes); an older git is expected to ignore them, so the check would be skipped without a word (not tried). |
| Worktree | Yes | Hooks are shared with the main work tree. `GIT_DIR` is set there, and the check's answers were the same. |

**Why amend can't be fixed in the hook.** The hook gets one argument, the message file, and a commit and an amend two seconds apart had identical arguments and environments. The one clue, `GIT_AUTHOR_DATE` equal to `HEAD`'s author date, is wrong both ways: `--amend --reset-author` doesn't match, and `git commit -C HEAD`, which isn't an amend, does. Reading git's command line from the parent process was not tried.

**Beyond the listed cases.**

- `git commit --no-verify` skips the hook.
- `git cherry-pick`, `git revert --no-edit` and `git rebase` didn't run `commit-msg`. The parser passes them too, so nothing is lost.
- Hooks aren't cloned, so every clone needs the install, and a missing one is silent.

### Telling Claude's commits from yours

`CLAUDECODE=1`, seen in the Bash and PowerShell tools. The Claude Code environment-variable docs also list hook commands, tmux sessions, MCP server subprocesses and IDE integrated terminals, so a commit you type in one of those terminals may be checked as Claude's. Anything Claude starts inherits it too, such as a test suite that commits. Your `!` commands were not tried and the docs don't name them.

### Finding the plugin after an update

The stub asks `claude plugin list --json` and takes `installPath` of the enabled `stoops-skills@stoops-skills` entry. Tried against the installed plugin; it took 0.6 s. A path written into the stub would not do: each version has its own folder, and the docs say an old one is removed only after at least 14 days, so the stub would go on running the old check (0.10.0 and 0.10.1 are still on this laptop). When the stub finds no plugin, including with no `claude` on `PATH`, it blocks. Not handled: several installs at different scopes (the first enabled one wins), and a plugin loaded from a folder. An actual plugin update was not run. `installed_plugins.json` holds the same path but isn't documented as an interface.
