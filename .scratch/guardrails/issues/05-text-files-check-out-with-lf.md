# 05: Text files check out with LF on Windows

**What to build:** Every text file in a Windows checkout has LF line endings, as it has in Git's index, so an edit or a patch meets one kind of line ending and a commit warns about none.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] With `core.autocrlf` true, a fresh checkout has no file with CRLF or mixed endings (`git ls-files --eol`).
- [ ] The existing checkout is refreshed to match, and no file's content changes in Git. Untracked and uncommitted work is left as it was.
- [ ] A file that isn't text, if the repo has or gains one, is not converted.
- [ ] `bash tests/all.sh`, `bash tests/page-check.sh` and the commit guard pass afterwards.
- [ ] The ticket records what another checkout or worktree has to do to pick this up.
