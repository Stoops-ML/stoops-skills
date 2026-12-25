# 02: Comments, redirects, continuations and heredocs are read as the shell reads them

Status: ready-for-agent

**What to build:** The hook's reading of a Bash or PowerShell command no longer trips over forms ordinary work produces.

**Blocked by:** 01

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] A commit with a valid trailer is allowed with `2>&1`, `>/dev/null`, `2>$null` or a pipe after it, and with a trailing `# comment`
- [x] The same commit split with a Bash `\` or a PowerShell backtick continuation is allowed
- [x] An apostrophe in a comment, a PowerShell `<# … #>` block or an earlier heredoc body no longer hides a following commit
- [x] `git commit` written inside a comment or a heredoc body is not treated as a commit
- [x] Unrecognised forms still deny (`CODING_STANDARDS.md`, drift check rule 1)
- [x] `bash tests/all.sh --since <base>` passes

## Trial notes

- Redirections and pipes were already read on the integration branch (`drift-check-friction` 01), and its `redirection:` cases still cover them. New cases: `comment:`, `continuation:` and `heredoc:` in `tests/drift-check.test.sh`.
- A PowerShell backtick continuation counts only between words (` `` ` after a blank). A `<#` that never closes stays in the words.
- A heredoc body is skipped only when its closing delimiter is found, and a delimiter starting with a digit is taken for a shift (`x << 2`). The opener stays in the words, so a commit fed by a heredoc (`-F - <<EOF`) is still denied as unseeable.
- An unquoted body runs its `$(…)` and backticks, so those are read as commands. When they can't be told apart (a `)` inside a quoted string, say), the whole body is read as commands, as before.
- Limit: a `git commit` in a heredoc fed to a shell (`bash <<'EOF'`) is no longer seen. It's a wrapper like `bash -c`, which the Spec puts out of scope.
- Limit: a `#` after a blank inside an unquoted `${x:- #}` is taken for a comment.
- `bash tests/all.sh --since b695a45`: passed, `drift-check.test.sh` 329 passed, 0 failed. It took 642 s on a busy machine, over the 120 s budget.
