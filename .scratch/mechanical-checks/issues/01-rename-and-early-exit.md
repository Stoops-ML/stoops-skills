# 01: Renames are checked, and non-commit commands exit early

Status: ready-for-agent

**What to build:** A source file renamed to an exempt path is still checked, and a shell command with no commit in it costs next to nothing.

**Blocked by:** None (can start immediately)

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] `git mv src/app.py src/app.md`, then a commit with no area file and no trailer, is denied (the same for a move under `tests/` or `docs/`)
- [ ] Input with no `commit` in it exits silently before `perl` or `git` starts
- [ ] A failure to read the input still blocks
- [ ] The notes give the hook's time on a non-commit command before and after
- [ ] `bash tests/all.sh --since <base>` passes
