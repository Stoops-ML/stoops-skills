# 06: Bump the plugin version for the trace check

**What to build:** Once the trace check runs in the hook, in `/conform` and in `/whats-next`, bump `version` in `.claude-plugin/plugin.json` (minor: a finished feature and a format change), in its own commit touching only `plugin.json`: `chore(release): bump plugin version to X.Y.0`.

**Blocked by:** 03, 04, 05

**Status:** ready-for-agent

- [ ] `plugin.json`'s version is the next minor version, in a commit that touches only that file
- [ ] `bash tests/all.sh` passes on the commit before the bump; give the `drift-check.test.sh` pass count in the notes
