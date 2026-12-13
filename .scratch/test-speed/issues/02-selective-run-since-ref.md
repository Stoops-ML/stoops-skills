# 02: Selective run with `--since <ref>`

**What to build:** `bash tests/all.sh --since <ref>` runs only the suites that cover the files changed since `<ref>`, counting uncommitted and untracked files too. A ticket that touches one script, or only tickets and docs, no longer pays for every suite. Each suite declares what it covers in a `# Covers:` header. A file that no header maps runs everything, so a selective run never skips a suite it should have run. `/implement` uses the selective run while working a ticket and the full run before the review. See `.scratch/test-speed/spec.md` (user stories 2, 5, 6, 8–17, 34).

**Blocked by:** 01 (Runner runs suites side by side)

**Status:** ready-for-agent

- [ ] `--since <ref>` compares `<ref>` with the working tree, plus untracked files that aren't ignored. It combines with `--serial`
- [ ] A ref git can't resolve is an error with a non-zero exit, and no suite runs
- [ ] Every real suite has a `# Covers:` header of git pathspec globs relative to the repo root. The fast suites (requirements check and syntax check) declare that they always run
- [ ] Selection, applied to each changed file:
  - [ ] a file on the ignore list (`.scratch/`, `docs/`, `GLOSSARY.md`, `CODING_STANDARDS.md`, `CLAUDE.md` and `.claude-plugin/plugin.json`, kept in the runner) selects nothing
  - [ ] otherwise, the file selects every suite whose header matches it, and a suite's own file always selects that suite
  - [ ] a change to the runner selects every suite
  - [ ] a file that no header matches selects every suite
- [ ] The always-run suites run on every selective run, so a selective run is never empty
- [ ] On a selective run, any coverage pattern that matches no tracked file makes the runner exit with an error naming the suite and the pattern, before it runs anything. A full run doesn't check headers
- [ ] The runner prints the suites it selected and why the rest were skipped. When an unmapped file forced a full run, it names that file
- [ ] A selective run is checked against the 120 s budget
- [ ] New runner-suite cases, using stub suites with headers set per case: selection by header, by a suite's own file and by a runner change; the ignore list; the full run for an unmapped file; uncommitted and untracked files; the always-run suites; a bad ref; the stale-header error
- [ ] A new syntax-check case checks that every `# Covers:` pattern in the real suites matches at least one tracked file
- [ ] The workflow doc's Tests section covers `--since`, the coverage header and the ignore list. Its `/implement` steps use `--since <base>` while working a ticket and the full run once before the review
- [ ] `bash tests/all.sh` passes
