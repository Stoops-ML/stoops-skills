# 02: The drift check times out on a busy machine

**What to build:** `hooks/hooks.json` gives the drift check 30 seconds, and a timeout blocks the commit. With several agents running test suites at once, three commits were blocked this way on 2026-12-25, though the trace check, the slowest part, takes about 4 seconds on that machine when idle. Raise the limit to 120 seconds.

**Blocked by:** none

**Status:** ready-for-agent

- [x] The timeout is 120 seconds (`tests/drift-check.test.sh`, the `hooks.json` case)

## Trial notes

- The message a timeout gives ("timed out; blocking because onFailure is "block"") is Claude Code's own, so the plugin can't add to it that a retry is safe.
