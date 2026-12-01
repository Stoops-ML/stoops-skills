# 03: Drift check: exempt patterns and `.drift-ignore`

**What to build:** Commits that can't change behaviour are no longer blocked. These are commits that only touch tests, lockfiles, docs, `.scratch/` or repo plumbing, and commits that only touch paths the repo lists in `docs/requirements/.drift-ignore`. Manifests such as `package.json` and `pyproject.toml` stay checked. Deny messages name at most two files.

Spec: `.scratch/spec-driven-workflow/spec.md` (Drift check hook § Default exempt patterns; user stories 46–48, 53).

**Blocked by:** 02 (Drift check: core rule end to end)

**Status:** resolved

- [x] The default exempt patterns from the spec are applied: tests (`test/`, `tests/`, `__tests__/`, `*.test.*`, `*.spec.*`, `*_test.*`, `test_*.*`), lockfiles (`*.lock`, `package-lock.json`, `pnpm-lock.yaml`, `uv.lock`, `Cargo.lock`, `go.sum`), docs (`*.md`, `docs/**`, `.scratch/**`) and plumbing (`.gitignore`, `.gitattributes`, `.editorconfig`, `.github/**`, `.claude/**`, `LICENSE*`)
- [x] A commit staging only exempt files passes without a trailer
- [x] `package.json` and `pyproject.toml` are not exempt
- [x] Patterns in `docs/requirements/.drift-ignore` (gitignore syntax, including comments, blank lines, negation and directory patterns) add to the defaults and never replace them
- [x] A missing `.drift-ignore` means defaults only
- [x] A `# conform: pending areas` block in `.drift-ignore` is treated like any other patterns, so paths in pending Areas don't trigger the check
- [x] Deny message 1 lists at most two non-exempt file names, then "+N more"
- [x] Harness tests cover each default pattern group, the manifest case, `.drift-ignore` additions and negation, the pending block, and the "+N more" formatting

**Notes from implementation:**

- `.drift-ignore` is read from `HEAD`, not the index, so a commit can't exempt its own files (found in review: staging a `.drift-ignore` with `*` next to source files passed). A change to `.drift-ignore` must be committed before the files it exempts. Conform's install commit and per-Area commits are unaffected: they stage area files or only exempt files.
- Matching is case-sensitive on every OS (`core.ignoreCase=false`), so the same commit gets the same result on Windows and Linux.
- `docs/requirements/README.md` is now exempt under `docs/**`. It still doesn't count as an area file.
