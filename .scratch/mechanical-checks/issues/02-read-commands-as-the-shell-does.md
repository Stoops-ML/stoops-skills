# 02: Comments, redirects, continuations and heredocs are read as the shell reads them

Status: ready-for-agent

**What to build:** The hook's reading of a Bash or PowerShell command no longer trips over forms ordinary work produces.

**Blocked by:** 01

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] A commit with a valid trailer is allowed with `2>&1`, `>/dev/null`, `2>$null` or a pipe after it, and with a trailing `# comment`
- [ ] The same commit split with a Bash `\` or a PowerShell backtick continuation is allowed
- [ ] An apostrophe in a comment, a PowerShell `<# … #>` block or an earlier heredoc body no longer hides a following commit
- [ ] `git commit` written inside a comment or a heredoc body is not treated as a commit
- [ ] Unrecognised forms still deny (`CODING_STANDARDS.md`, drift check rule 1)
- [ ] `bash tests/all.sh --since <base>` passes
