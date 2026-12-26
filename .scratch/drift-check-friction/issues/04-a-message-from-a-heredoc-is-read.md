# 04: A commit message fed by a heredoc is denied

**What to build:** `git commit -F - <<'EOF' … EOF` is denied with "can't see what this commit will include", though the whole message is in the command. In `hooks/drift-check.sh`, read the body of a heredoc attached to the commit as its message, then check the commit as usual. Fails closed, under `CODING_STANDARDS.md` § Drift check hook: a heredoc on the commit is the only standard input that is read.

This is ordinary work, so under `docs/adr/0003-drift-check-is-a-reminder.md` the denial is a defect. In this machine's Claude Code transcripts on 2026-12-26, across all projects, about one commit call in five fed `git commit -F -` from a heredoc (nearly all with a quoted delimiter); none piped the message in. It was denied by design until now: `.scratch/mechanical-checks/issues/02-read-commands-as-the-shell-does.md`, trial notes.

**Blocked by:** none

**Status:** resolved

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] A commit whose `-F -`, `-qF -` or `--file=-` is fed by a heredoc (`<<'EOF'`, `<<"EOF"`, `<<\EOF`, `<<EOF`, or `<<-` with any of these) is checked as the same message passed with `-m` would be: allowed with an area file or a valid trailer, denied with message 1 without (`tests/drift-check.test.sh`; the case "a commit fed by one is still denied with message 2" changes)
- [x] An unquoted body that the shell would expand (`$`, backticks, or a backslash it processes) is denied with message 3, so an unexpanded variable never counts as a trailer's reason (same)
- [x] Piped input, `<<<`, `< file` and a bare `-F -` are denied with message 3 (same)
- [x] A heredoc that isn't plainly the commit's standard input stays denied: no closing delimiter, another file descriptor (`3<<EOF`), or a second redirection of standard input (same)
- [x] A path or `-a` beside the heredoc, or `git add` in the same command, is still denied with message 2 (same)
- [x] A `smoke:` case covers it, so the pre-commit hook runs it
- [x] `bash tests/all.sh --since <base>` passes

## Notes

- `bash tests/all.sh --since dbbdbc1` ran all 10 suites (the untracked `.obsidian/` files select every suite) and passed: `drift-check.test.sh` 432 passed, 0 failed.
- A heredoc counts only when its `<<` starts a word. A commit whose only heredoc is glued (`-F -<<'EOF'`) is read as before and stays blocked.
- Review found that a second redirection glued to an option (`-uno<msg.txt`) was allowed; any such `<` now counts.
- Documented limit (ADR 0003): an arithmetic shift by a variable before the commit (`(( 1<<EOF ))`) is taken for a heredoc, and can take the commit's body.
- `README.md` § The drift check says where the message is read from.
