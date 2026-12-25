# 01: Renames are checked, and non-commit commands exit early

Status: ready-for-agent

**What to build:** A source file renamed to an exempt path is still checked, and a shell command with no commit in it costs next to nothing.

**Blocked by:** None (can start immediately)

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] `git mv src/app.py src/app.md`, then a commit with no area file and no trailer, is denied (the same for a move under `tests/` or `docs/`)
- [x] Input with no `commit` in it exits silently before `perl` or `git` starts
- [x] A failure to read the input still blocks
- [x] The notes give the hook's time on a non-commit command before and after
- [x] `bash tests/all.sh --since <base>` passes

## Trial notes

- Renames: the staged-file list is now taken with `--no-renames`. A rename between source paths lists both names in the deny message.
- Early exit: the hook reads its input with `cat`, the one program a non-commit command starts. It exits only when the input looks like a whole JSON object with no `commit` in it, so empty or cut-off input still reaches `perl` and blocks. A failed `cat` blocks through `set -e`.
- Hook time on a non-commit command (`ls -la`), Windows laptop, median of 25 runs interleaved, with other work running on the machine: **before 1458 ms, after 276 ms** (an empty script under the same `bash --noprofile --norc`: 292 ms). With a 150 KB command: before 1595 ms, after 224 ms. An earlier, quieter pass gave 715 ms before.
- `bash tests/all.sh --since 95a1e1d`: passed, `drift-check.test.sh` 243 passed, 0 failed. It took 445 s on the busy machine, over the 120 s budget.
