# 03: Drift check: exempt patterns and `.drift-ignore`

**What to build:** Commits that can't change behaviour are no longer blocked. These are commits that only touch tests, lockfiles, docs, `.scratch/` or repo plumbing, and commits that only touch paths the repo lists in `docs/requirements/.drift-ignore`. Manifests such as `package.json` and `pyproject.toml` stay checked. Deny messages name at most two files.

Spec: `.scratch/spec-driven-workflow/spec.md` (Drift check hook § Default exempt patterns; user stories 46–48, 53).

**Blocked by:** 02 (Drift check: core rule end to end)

**Status:** ready-for-agent

- [ ] The default exempt patterns from the spec are applied: tests (`test/`, `tests/`, `__tests__/`, `*.test.*`, `*.spec.*`, `*_test.*`, `test_*.*`), lockfiles (`*.lock`, `package-lock.json`, `pnpm-lock.yaml`, `uv.lock`, `Cargo.lock`, `go.sum`), docs (`*.md`, `docs/**`, `.scratch/**`) and plumbing (`.gitignore`, `.gitattributes`, `.editorconfig`, `.github/**`, `.claude/**`, `LICENSE*`)
- [ ] A commit staging only exempt files passes without a trailer
- [ ] `package.json` and `pyproject.toml` are not exempt
- [ ] Patterns in `docs/requirements/.drift-ignore` (gitignore syntax, including comments, blank lines, negation and directory patterns) add to the defaults and never replace them
- [ ] A missing `.drift-ignore` means defaults only
- [ ] A `# conform: pending areas` block in `.drift-ignore` is treated like any other patterns, so paths in pending Areas don't trigger the check
- [ ] Deny message 1 lists at most two non-exempt file names, then "+N more"
- [ ] Harness tests cover each default pattern group, the manifest case, `.drift-ignore` additions and negation, the pending block, and the "+N more" formatting
