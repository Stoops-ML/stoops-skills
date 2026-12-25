# 06: Can a git `commit-msg` hook replace reading shell commands?

Status: ready-for-agent
Type: prototype

**What to build:** A throwaway `commit-msg` hook, tried in scratch repos, and a verdict on whether it can replace the command parsing.

**Blocked by:** 03, 05

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] The comments record, for each, whether it works and how it was tried: amend (git doesn't tell `commit-msg` that a commit is one), merge commits, `-a`, commits from the Bash and PowerShell tools, a repo that already has hooks or sets `core.hooksPath`, and a worktree
- [ ] The comments say how the hook tells Claude's commits from yours (`CLAUDECODE=1` was seen in Claude's Bash shell; PowerShell is untried)
- [ ] The comments say how a per-repo stub finds the plugin's check after a plugin update moves it
- [ ] Verdict: adopt, with a follow-up Spec, only if every case above works; otherwise keep the parser
