# Coding standards

Rules for reviewing changes in this repo. Each is a judgement call a reviewer applies to the diff; anything a check can enforce lives in a check instead.

## Drift check hook

Applies to `hooks/drift-check.sh`, the Perl programs it runs (`lib/*.pl`) and `tests/drift-check.test.sh`.

1. **Fails closed.** Nothing the commit itself controls (its staged files, its message, its paths) may loosen the check. Rule data such as `.drift-ignore` comes from `HEAD`; the one exception is the trace check on a commit that installs the workflow (no requirements README at `HEAD`), which reads the staged `.drift-ignore`. The other: a path `HEAD` doesn't have is claimed by the staged Area table, so new code and its table row land together. The stale-path denial also reads the staged table, to see whether the commit updated it. Any unexpected error exits non-zero, so `onFailure: "block"` stops the commit. Flag any path where an error, an empty result or a missing file reads as "allow". Parsing recognises known-safe forms and treats anything unrecognised as a deny: allowlists, not denylists. Flag a list of dangerous commands or options that lets everything else through.
2. **Same result on every OS.** Path matching is case-sensitive, and no decision depends on the filesystem's case or line-ending behaviour. Flag a new git call that inherits `core.ignoreCase` or similar platform defaults where it matters.
3. **Runtime.** bash, git, coreutils, and the perl + `JSON::PP` that ship with Git Bash. Flag node, python, jq or any other dependency.
4. **One test seam.** Tests feed the hook the `PreToolUse` JSON on stdin with a throwaway repo as the working directory, and assert allow or deny plus the full deny message. Flag tests that source the script, call its internals, or assert on anything else.

## Skill files

Applies to `skills/*/SKILL.md` and the files they read.

1. **One place per rule.** Flag a rule, caveat or guard stated in two places (a table and the prose under it, the same stop condition in two steps). Keep it where the agent applies it and point to it from elsewhere.
2. **Glossary terms.** Flag a term that has a `GLOSSARY.md` entry written another way, or an undefined term (such as "gap list") used as if it were defined.
3. **Every step ends on a checkable condition.** Flag a step whose end the agent can't tell, such as "until understood".
4. **Branches stay out of the main flow.** Flag first-run-only or resume-only material in the body of a skill that serves both; it belongs in a sibling file behind a pointer.
5. **Resumable.** For any state the skill writes before it commits, check that its own guards let a later session pick up from it.
6. **Positive instructions.** Flag a prohibition that can be written as the behaviour to do instead.

## Skill scripts and `lib/`

Applies to `skills/*/*.sh` and `lib/*.sh`. Code shared by more than one skill lives in `lib/`.

1. **Shared rules live in `lib/`.** Flag a ticket rule (status, blockers, open, frontier) restated in a skill script instead of called from `lib/tickets.sh`.
2. **Sourced files own their names.** Every variable a `lib/` function assigns is declared `local`, so a script that sources the file keeps its own. The exception is a result a function hands back in a variable instead of through `$(...)` (a subshell is slow on Git Bash): the file declares it at its top under a prefix it names as its own, such as `lib/tickets.sh`'s `TK_*` and `tk_*`.
3. **Paths survive spaces.** The pre-commit hook refuses a `for` loop over `$(ls …)` or `$(find …)`. Flag any other file list built by word-splitting a command's output (such as `for f in $(git ls-files)`); loop over a glob, or `while IFS= read -r` from the command.

## Tests

Applies to `tests/*.test.sh`.

1. **Negative checks prove their subject exists.** A case asserting that something is absent (no match, no change, a clean tree) first asserts that the file or output it inspects exists, or makes it happen in the same case. Flag a case that passes when the code under test does nothing.
2. **Waits match assertions.** A case waits for the very thing it then asserts. Flag a wait on one output followed by an immediate check of another that is written later.
