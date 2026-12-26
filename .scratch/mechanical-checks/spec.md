Status: ready-for-agent

# Mechanical checks

## Problem Statement

The drift check lets ordinary commits through that it should stop, and stops honest ones. A commit after `cd`, after a comment holding an apostrophe, or of a source file renamed to an exempt path passes unchecked. A commit with a correct trailer is refused when the command also redirects output or ends in a comment. A commit that stages a test takes about 22 s on a 5,000-file repo and about 35 s on a 12,000-file one, past the hook's 30 s limit, and a timeout blocks. Removing a test that a Verification names goes unnoticed when the file doesn't match the test-file patterns.

## Solution

Fix the holes and false refusals that ordinary work hits, make the trace check read git trees instead of two full checkouts, and then find out by prototype whether a git `commit-msg` hook can replace the reading of shell commands. The drift check is a reminder, not a gate (`docs/adr/0003-drift-check-is-a-reminder.md`).

## User Stories

1. As a user, I want a commit made after `cd` or with `git -C` to be checked in the repo it commits to, so that worktree work isn't skipped.
2. As a user, I want comments, heredoc bodies, redirects and line continuations read as the shell reads them, so that honest commits pass and careless ones don't.
3. As a user, I want a renamed source file checked under its old path too, so that a rename can't drop it from the check.
4. As a user, I want a shell command with no commit in it to cost next to nothing.
5. As a user of a large repo, I want a commit that stages a test to finish well inside the hook's time limit.
6. As a user, I want removing a test a Verification names to be caught wherever the file is.
7. As a user, I want test fixtures holding made-up Requirement IDs to be committable.
8. As the developer, I want the drift check suite to run faster.

## Implementation Decisions

- **Order.** The hook fixes and the trace check can be built side by side. The prototype comes after both.
- **No language port.** The checks stay in the plugin, in Bash and Perl. Speed comes from fewer program starts and no checkouts. Perl replaces Bash only where it removes repeated program starts.
- **Directory of a commit.** The hook follows `cd`, `pushd`, `Set-Location` and `git -C` when the path is literal. When it can't work the directory out, it denies if the session's directory is in a conformed repo, and otherwise stays silent, as it does in any repo that hasn't adopted the workflow.
- **Early exit.** Input with no `commit` in it exits in plain Bash, before `perl` starts. Deliberately split spellings are a documented limit.
- **Trace check.** It reads git trees for the hook and the working tree for `/conform`. It decides itself which changed files matter, including files a Verification names. Matching paths against patterns lives in one place that the drift check uses too. Rule data such as `.drift-ignore` still comes from `HEAD` when the hook asks, except that while `HEAD` has no requirements README the commit that installs the workflow applies its own (added after review, 2026-12-26).
- **Fixtures.** `.drift-ignore` excludes test files from the trace check's ID scan, except files a Verification names.
- **Git hook.** Prototype only. It is adopted only if it handles amend, merge commits, `-a`, commits from PowerShell and repos that already have hooks. Otherwise the parser stays. If adopted, `/conform` installs a stub that calls the plugin's check, stops rather than overwrite an existing hook, and the hook acts only on Claude's commits.

## Testing Decisions

- The drift check keeps its one seam (`CODING_STANDARDS.md`, drift check rule 4): the `PreToolUse` JSON on stdin, a throwaway repo, allow or deny with the message.
- The trace check is tested at its command line, in both modes.
- The trace work records the drift check suite's time before and after, measured the same way.

## Out of Scope

- Workarounds ordinary work doesn't produce: `bash -c`, `env` or `timeout` wrappers, git aliases.
- A `-F` message file written by the same command as the commit.
- A deleted or whitespace-only area file answering for a source change.
- A quoted "shall" counting in the requirement check.
- Running the suites in WSL, and porting the checks to another language.
