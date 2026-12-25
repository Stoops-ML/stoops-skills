# 03: The check follows the commit to its directory

Status: ready-for-agent

**What to build:** A commit is checked in the repo it goes to, and the README says what the drift check is and isn't.

**Blocked by:** 02

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] `cd <repo> && git commit`, `pushd`, `Set-Location` and `git -C <dir>` with a literal path are checked in that directory
- [x] A commit after `cd` into a repo that hasn't adopted the workflow is allowed, also from a conformed session directory
- [x] `git -C "$PWD"`, `$(pwd)`, `$env:X` and any other directory the hook can't work out are denied with the fix when the session directory is in a conformed repo, and allowed otherwise
- [x] The README calls the drift check a reminder and lists the limits in the spec's Out of Scope
- [x] `bash tests/all.sh --since <base>` passes

## Trial notes

- New cases: `directory:` in `tests/drift-check.test.sh`.
- A `cd` is followed only where it takes effect for what comes after it. It counts as unknown inside `{ }`, `if`, a loop or `case`, after `||`, before a pipe or `&` in Bash, after `popd`, to a directory that doesn't exist yet, and, once its `&&` list ends, when another command came before it in that list (`git status && cd x; git commit`). `cd x || exit` is followed.
- `~` isn't a literal path, so `cd ~/repo` is unknown.
- A later literal absolute path finds the directory again (`cd "$X"; git -C /abs/repo commit`).
- With two commits in one command, the second is still denied as unseeable when either goes to an adopted repo.
- An unquoted `$(…)`, backtick or PowerShell `(…)` given as a directory is read as one word; before, it could hide the `commit` after it.
- The README lists the Spec's Out of Scope limits of the drift check; "WSL and porting" isn't one, so it isn't there.
- `bash tests/all.sh --since 6c767a1`: passed, `drift-check.test.sh` 394 passed, 0 failed. It took 1029 s with other agents' runs on the machine, over the 120 s budget. The README changed after that run chose its suites, so `tests/templates.test.sh` and `tests/ticket-board.test.sh readme` were run on their own: both passed.
