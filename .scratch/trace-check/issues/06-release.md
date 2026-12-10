# 06: Bump the plugin version for the trace check

**What to build:** Once the trace check runs in the hook, in `/conform` and in `/whats-next`, bump `version` in `.claude-plugin/plugin.json` (minor: a finished feature and a format change), in its own commit touching only `plugin.json`: `chore(release): bump plugin version to X.Y.0`.

**Blocked by:** 03, 04, 05

**Status:** resolved

- [x] `plugin.json`'s version is the next minor version, in a commit that touches only that file
- [x] `bash tests/all.sh` passes on the commit before the bump; give the `drift-check.test.sh` pass count in the notes

## Notes

- `0.5.0` → `0.6.0` in 97150c9, which touches only `.claude-plugin/plugin.json`.
- `bash tests/all.sh` ran on 90ee806 (the commit before the bump), in a detached worktree so that uncommitted edits in the main tree weren't tested: all 8 suites passed. `drift-check.test.sh`: 196 passed, 0 failed, 0 skipped.
