# 05: Text files check out with LF on Windows

**What to build:** Every text file in a Windows checkout has LF line endings, as it has in Git's index, so an edit or a patch meets one kind of line ending and a commit warns about none.

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] With `core.autocrlf` true, a fresh checkout has no file with CRLF or mixed endings (`git ls-files --eol`).
- [x] The existing checkout is refreshed to match, and no file's content changes in Git. Untracked and uncommitted work is left as it was.
- [x] A file that isn't text, if the repo has or gains one, is not converted.
- [x] `bash tests/all.sh`, `bash tests/page-check.sh` and the commit guard pass afterwards.
- [x] The ticket records what another checkout or worktree has to do to pick this up.

## Picking this up in another checkout or worktree

The rule reaches a branch when `main` is merged into it (or it is rebased), and Git rewrites only the files that merge changes. To rewrite the rest, in Git Bash, at the checkout's root:

1. Commit or stash, until `git status --untracked-files=no` lists nothing. The next step discards uncommitted changes to tracked files.
2. `git ls-files -z | xargs -0 rm -f -- && git checkout -- .` (`-f` passes over files a sparse checkout leaves out, which would otherwise stop the command before the files are written back)

A checkout of a branch without the rule still writes CRLF, so switching to one brings CRLF back in the files the switch rewrites. That stops once the branch has the rule.

## Trial notes

Run by hand on Windows, `core.autocrlf` true, with scripts that aren't kept in the repo.

- Before: a fresh clone of `main` had 212 of 249 files CRLF or mixed. After: 0, with a clean `git status`.
- A binary file added to that clone was committed and checked out byte for byte.
- The existing checkout: 158 files rewritten, each first compared with the index apart from carriage returns; all 249 then `w/lf`, no diff against `HEAD`, and the untracked file's hash unchanged.
- The steps above, tried on a CRLF clone after pulling the rule: 211 files still CRLF or mixed after the pull, 0 after step 2, and an untracked file was left.
- `bash tests/all.sh`: all 10 suites passed (`drift-check.test.sh` 611 passed, 0 failed, 0 skipped), in 1029 s, over the 300 s budget. `bash tests/page-check.sh` and the commit guard passed.
- No other worktree was changed.
- After the review: a PDF with CRLF and no NUL byte, which `text=auto` alone converts, was committed and checked out byte for byte once `*.pdf binary` was added. Step 2, with `rm -f`, completed in a sparse checkout and left a clean status. Other non-text files are left to Git's detection. `bash tests/all.sh` passed again (611 `drift-check.test.sh` cases).
