# stoops-skills

A Claude Code plugin that adds a spec-driven workflow, where the documented Requirements always match the code, on top of [mattpocock-skills](https://github.com/mattpocock/skills).

## Install

Add this repo as a marketplace, then install the plugin from it:

```
/plugin marketplace add <owner>/<repo>
/plugin install stoops-skills@stoops-skills
```

Before the repo is on GitHub, add the marketplace from a local clone instead:

```
/plugin marketplace add /path/to/stoops-skills
```

Installing stoops-skills pulls in mattpocock-skills automatically. It isn't pinned to a version, so Matt's updates keep arriving. stoops-skills is tested with mattpocock-skills 1.3.1.

mattpocock-skills comes from the official `claude-plugins-official` marketplace, which Claude Code normally adds for you. If the install warns that the dependency couldn't be installed, add that marketplace and install again:

```
/plugin marketplace add anthropics/claude-plugins-official
/plugin install stoops-skills@stoops-skills
```

The skills are `/conform` and `/whats-next`. Their full names are `/stoops-skills:conform` and `/stoops-skills:whats-next`.

### The drift check

The plugin ships a `PreToolUse` hook that checks each `git commit` Claude runs. A commit that stages a source file must also change a Requirements area file (any `docs/requirements/*.md` other than `README.md`). If observable behaviour doesn't change, the commit message can end with the trailer `Requirements: unchanged — <reason>` instead.

- Files that can't change behaviour are exempt, so a commit of only these passes:
  - tests: `test/`, `tests/`, `__tests__/`, `*.test.*`, `*.spec.*`, `*_test.*`, `test_*.*`
  - lockfiles: `*.lock`, `package-lock.json`, `pnpm-lock.yaml`, `uv.lock`, `Cargo.lock`, `go.sum`
  - docs: `*.md`, `docs/**`, `.scratch/**`
  - repo plumbing: `.gitignore`, `.gitattributes`, `.editorconfig`, `.github/**`, `.claude/**`, `LICENSE*`

  Manifests such as `package.json` and `pyproject.toml` are still checked.
- To exempt more files, such as generated code or vendored libraries, list them in `docs/requirements/.drift-ignore`. It uses gitignore syntax, so a `!pattern` can't re-include a file under an excluded directory (write `vendor/*`, not `vendor/`, if you need exceptions). Its patterns add to the defaults and can't replace them: a `!pattern` there re-includes only files that the same file exempted. The hook reads the file as committed in `HEAD`, so a commit can't exempt its own files: commit a change to `.drift-ignore` before the files it exempts.
- Patterns match case-sensitively on every OS, so `Docs/` is not `docs/`.
- The check is active only in repos that have `docs/requirements/README.md`. Elsewhere it does nothing.
- Only `git commit` is checked. `merge`, `rebase`, `cherry-pick` and `revert` pass.
- Only Claude's commits are checked. The hook is a Claude Code hook, not a git hook, so your own commits are never touched.
- It needs **Claude Code v2.1.295 or later**, for `onFailure: "block"`. With that setting, a hook that crashes or times out blocks the commit instead of letting it through.
- It runs in bash using the perl that ships with Git Bash. It doesn't need node, python or jq.

### Developing the plugin

Load the plugin straight from a checkout, next to mattpocock-skills:

```
claude --plugin-dir /path/to/mattpocock-skills --plugin-dir /path/to/stoops-skills
```

If mattpocock-skills is already installed and enabled, `claude --plugin-dir /path/to/stoops-skills` is enough.

Run the drift check's tests with Git Bash (they need only bash, perl and git). A full run takes a few minutes on Windows. Pass some text to run only the cases whose names contain it:

```
bash tests/drift-check.test.sh
bash tests/drift-check.test.sh drift-ignore
```
