# 02: `/conform` handles a repo with no source

Status: resolved
Blocked by: None (can start immediately)

## What to build

Running `/conform` in a repo with no source does the install and nothing else. A repo has no source when it has zero tracked paths that are non-exempt under the drift check's default exempt patterns; no flag or question is involved. `/conform` then skips proposing Areas, `.drift-ignore` patterns and Legacy IDs, and skips Area drafting. The install is one commit: the `CLAUDE.md` section, the `CODING_STANDARDS.md` section, and `docs/requirements/README.md` written last with a header-only Area table. `.drift-ignore` gets a header comment and no pending-areas block. No `.scratch/conform/progress.md` is written, so a re-run reads the repo as fully conformed and says there is nothing to do. The post-install report says the drift check is on now, that the first commit staging source needs a requirements change or the `Requirements: unchanged — <reason>` trailer, and that `/to-spec` proposes the first Area when the first idea reaches it. The existing report stays for repos with source.

## Acceptance criteria

- [x] `skills/conform/SKILL.md` has the no-source branch, and says which steps it skips.
- [x] The requirements README template renders with a header-only Area table when there are no Areas.
- [x] The no-source install writes `.drift-ignore` with a header comment and no pending-areas block, and writes no `progress.md`.
- [x] The no-source report states the three facts above and does not say "Areas are all pending, so nothing is blocked".
- [x] A re-run in a no-source repo that is already installed does nothing and says so.
- [x] The existing flow for a repo with source is unchanged.
- [x] `tests/templates.test.sh` checks the no-source branch, the report and the template links, and passes.

## Notes

`tests/templates.test.sh` passes. No trial was run; the no-source trial is ticket 03. Review fixes: the branch moved to `skills/conform/no-source.md`, and step 5's pending-areas report is limited to repos with source.
