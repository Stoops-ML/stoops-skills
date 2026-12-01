# Coding standards

Rules for reviewing changes in this repo. Each is a judgement call a reviewer applies to the diff; anything a check can enforce lives in a check instead.

## Drift check hook

Applies to `hooks/drift-check.sh` and `tests/drift-check.test.sh`.

1. **Fails closed.** Nothing the commit itself controls (its staged files, its message, its paths) may loosen the check. Rule data such as `.drift-ignore` comes from `HEAD`. Any unexpected error exits non-zero, so `onFailure: "block"` stops the commit. Flag any path where an error, an empty result or a missing file reads as "allow". Parsing recognises known-safe forms and treats anything unrecognised as a deny: allowlists, not denylists. Flag a list of dangerous commands or options that lets everything else through.
2. **Same result on every OS.** Path matching is case-sensitive, and no decision depends on the filesystem's case or line-ending behaviour. Flag a new git call that inherits `core.ignoreCase` or similar platform defaults where it matters.
3. **Runtime.** bash, git, coreutils, and the perl + `JSON::PP` that ship with Git Bash. Flag node, python, jq or any other dependency.
4. **One test seam.** Tests feed the hook the `PreToolUse` JSON on stdin with a throwaway repo as the working directory, and assert allow or deny plus the full deny message. Flag tests that source the script, call its internals, or assert on anything else.
