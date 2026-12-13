# 02: Selective run with `--since <ref>`

**What to build:** `bash tests/all.sh --since <ref>` runs only the suites that cover the files changed since `<ref>`, counting uncommitted and untracked files too. A ticket that touches one script, or only tickets and docs, no longer pays for every suite. Each suite declares what it covers in a `# Covers:` header. A file that no header maps runs everything, so a selective run never skips a suite it should have run. `/implement` uses the selective run while working a ticket and the full run before the review. See `.scratch/test-speed/spec.md` (user stories 2, 5, 6, 8–17, 34).

**Blocked by:** 01 (Runner runs suites side by side)

**Status:** resolved

- [x] `--since <ref>` compares `<ref>` with the working tree, plus untracked files that aren't ignored. It combines with `--serial`
- [x] A ref git can't resolve is an error with a non-zero exit, and no suite runs
- [x] Every real suite has a `# Covers:` header of git pathspec globs relative to the repo root. The fast suites (requirements check and syntax check) declare that they always run
- [x] Selection, applied to each changed file:
  - [x] a file on the ignore list (`.scratch/`, `docs/`, `GLOSSARY.md`, `CODING_STANDARDS.md`, `CLAUDE.md` and `.claude-plugin/plugin.json`, kept in the runner) selects nothing
  - [x] otherwise, the file selects every suite whose header matches it, and a suite's own file always selects that suite
  - [x] a change to the runner selects every suite
  - [x] a file that no header matches selects every suite
- [x] The always-run suites run on every selective run, so a selective run is never empty
- [x] On a selective run, any coverage pattern that matches no tracked file makes the runner exit with an error naming the suite and the pattern, before it runs anything. A full run doesn't check headers
- [x] The runner prints the suites it selected and why the rest were skipped. When an unmapped file forced a full run, it names that file
- [x] A selective run is checked against the 120 s budget
- [x] New runner-suite cases, using stub suites with headers set per case: selection by header, by a suite's own file and by a runner change; the ignore list; the full run for an unmapped file; uncommitted and untracked files; the always-run suites; a bad ref; the stale-header error
- [x] A new syntax-check case checks that every `# Covers:` pattern in the real suites matches at least one tracked file
- [x] The workflow doc's Tests section covers `--since`, the coverage header and the ignore list. Its `/implement` steps use `--since <base>` while working a ticket and the full run once before the review
- [x] `bash tests/all.sh` passes

## Notes

- **Pattern matching.** The runner matches `# Covers:` patterns in bash with git's default pathspec rule (exact path, a directory prefix, or a glob where `*` also matches `/`), against one `git ls-files` and one `git diff` listing, so the check costs a fixed handful of process starts. The syntax-check case asks git itself (`git ls-files -- <pattern>`) per pattern, which cross-checks the runner's rule on the real headers. Patterns are space-separated, so a pattern can't hold a space.
- **Headers.** Each suite's header includes the scripts its script runs or sources (for example `lib/tickets.sh` and `lib/trace-check.sh` for the facts suite, `lib/req-check.sh` for the drift check). `syntax-check` is `always` and also names `.claude/hooks/syntax-check.sh`, so a change to the hook doesn't force a full run. Files no suite covers (the trial scripts in `tests/`, `.gitignore`, `.claude/settings.json`, `.claude-plugin/marketplace.json`) force a full run, by design.
- **Budget for a full run through `--since`.** A `--since` run that skips no suite (the runner changed, or an unmapped file) is held to the 300 s full budget, not the 120 s selective one. The first real run here selected every suite because the runner changed, and warned against 120 s, which told nothing. A runner case checks both budgets.
- **Deletions and renames.** `git diff --no-renames` lists both sides of a rename, and a deleted file still selects its suite (a runner case checks the delete).
- **Mutations.** Dropping `.scratch/` from the ignore list, and dropping the unmapped-file fallback, each failed the matching runner cases. Disabling the runner-change rule still runs every suite (the runner is then an unmapped file); the "says the runner changed" check caught it. A stale pattern in a real header failed the new syntax-check case.
- **Full run.** `bash tests/all.sh --since HEAD` before the commit selected all 10 suites (the runner changed) and all passed, in 318 s side by side. `drift-check.test.sh`: 197 passed, 0 failed. The runner suite takes 60 s on its own now (26 s before), and 273 s beside the others, as its new cases build a git repo and run git per case. The budget fix and the hiding of git's warnings after that run touched only `tests/all.sh` and `tests/runner.test.sh`, and the runner suite passes on them.
- **Review fixes.** From the Standards and Spec review:
  - `lib/trace-check.sh` runs `lib/req-check.sh`, so the headers of `trace-check`, `whats-next-facts`, `ticket-board` and `ticket-perf` now name `lib/req-check.sh`. Before, a change to it ran only the drift check, hook-try and templates suites, and silently skipped these four. `ticket-perf` also names `lib/test-patterns.gitignore`, which trace-check reads.
  - The workflow doc gives the runner suite's new time.
  - The spec's Budgets bullet records that a `--since` run selecting every suite is held to the full budget.
  - Left as is: the second pathspec check in the syntax-check case, which asks git and so cross-checks the runner's own matcher. The ignore list in the workflow doc stays, since this ticket asks the doc to cover it. The selective block stays inline in `tests/all.sh`; it runs once, top to bottom.
