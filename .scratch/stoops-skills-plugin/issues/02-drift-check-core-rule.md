# 02: Drift check: core rule end to end

**What to build:** The drift check hook ships in the plugin and blocks a commit by Claude that stages a source file without changing a Requirements area file, unless the commit carries the `Requirements: unchanged — <reason>` trailer. This ticket covers the narrow path: a plain `git commit -m "…"` after a separate `git add`. Exempt patterns and the harder commit forms come in 03 and 04. It also builds the automated test harness that 03 and 04 extend.

Spec: `.scratch/spec-driven-workflow/spec.md` (Drift check hook; Testing Decisions; user stories 42, 43, 49, 50, 54–56).

**Blocked by:** 01 (Plugin skeleton and single-plugin marketplace)

**Status:** ready-for-agent

- [ ] The hook is registered by the plugin as `PreToolUse` with matcher `Bash|PowerShell` and `onFailure: "block"`, and the README or plugin docs state that it needs Claude Code v2.1.295 or later
- [ ] It is written in bash and parses the hook input with the perl and `JSON::PP` that ship with Git Bash. It does not need node, python or jq, and it parses `tool_input.command` itself
- [ ] In a repo without `docs/requirements/README.md` the hook allows everything, silently
- [ ] Only `git commit` is checked. `git merge`, `rebase`, `cherry-pick`, `revert` and non-git commands pass
- [ ] A commit that stages a non-exempt file and no area file (`docs/requirements/*.md` other than `README.md`) is denied with deny message 1 from the spec
- [ ] The same commit passes when it also stages any area file, or when its `-m` message ends with a `Requirements: unchanged — <reason>` trailer
- [ ] Test harness: each case builds a throwaway git repo, pipes the `PreToolUse` JSON for a `tool_input.command` into the hook with that repo as the working directory, and asserts allow or deny plus the deny message. It runs under Git Bash with only bash and perl
- [ ] Tests cover both the `Bash` and `PowerShell` tool names, the no-README pass, the non-commit passes, the deny, both ways to pass, and a crash case confirming the hook configuration blocks on failure
- [ ] Human commits are untouched: the hook is a Claude Code hook only, and no git hook is installed
