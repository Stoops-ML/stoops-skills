# 01: Deny a `restored` trailer naming a requirement retired by its status

**What to build:** A commit whose `Requirements: restored — req-xxx-nnn` trailer names a requirement that has a plain heading and `Status: retired` is denied, with the message a retired (struck-through) requirement already gets. Today it is accepted. A requirement is retired when its heading is struck through or its status says so; any other is active.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] A drift check case has a `restored` trailer naming a requirement with a plain heading and `Status: retired`, and asserts the full deny message; it fails before the fix
- [x] A `restored` trailer naming a struck-through requirement is still denied, and one naming a `proposed`, `approved` or `implemented` requirement still passes
- [x] Finishing a merge, the other trees are still tried as they are today, and a requirement retired by its status in the staged files doesn't count
- [x] A commit without a `restored` trailer starts no more processes than before
- [x] `bash tests/all.sh --since <base>` passes

## Trial notes

- Before the fix, `bash tests/drift-check.test.sh restored` failed the new status cases (Bash, PowerShell and merge) with `expected deny, got allow`.
- `bash tests/all.sh --since 181b786` passed: `drift-check.test.sh` 558 passed, 0 failed, 0 skipped. It took 1227 s with other agents running tests, so the budget warning fired.
- No process count was measured: by reading the code, `has_requirement` runs only for a `restored` line. It starts one `git grep` per tree tried, as before.
- The CRLF case is in the "proposed, approved or implemented" test, which also has a requirement with no Status line ahead of a retired one.
