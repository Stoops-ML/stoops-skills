# 08: Installed text and format version

**What to build:** The text `/conform` installs describes a monorepo, so that Matt's skills write Specs, tickets, blockers and requirements where the board and the checks look for them. See `.scratch/monorepo/spec.md`.

**Blocked by:** 03, 06, 07

**Status:** ready-for-agent

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] The installed instructions say a Feature confined to one Component keeps its Spec, tickets and stories file there, and a cross-Component one at the root
- [x] They give the one written form of a blocker in another Feature
- [x] They say which Component's Requirements behaviour goes in, including behaviour that spans Components
- [x] The README template has a root form, with the format, conventions and version marker, and a Component form holding only the Area table
- [x] The coding standards text matches
- [x] The format version goes up, with fixtures of the previous version kept for the templates suite
- [x] A re-run upgrades a root-only install to the new text (checked by the conform re-run trial script)
- [x] The glossary's Stories file entry agrees
- [x] `bash tests/all.sh --since <base>` passes

## Trial notes

- Built by Claude in a worktree with `/mattpocock-skills:tdd`, at the templates suite and the re-run trial script. Format v14 → v15; the v14 text is frozen in `tests/fixtures/`.
- The monorepo rules are all in rule 1 of the `CLAUDE.md` section, as one line: the section was already at its 15-line limit.
- The Component form is `templates/component-requirements-readme.md`. Nothing installs it yet (ticket 09). The templates suite runs the trace check on both README templates installed in a scratch monorepo.
- A `Source:` doc outside the Component, such as the root's stories file for a cross-Component Feature cited from a Component's area file, is written with `../`. The Spec says `Source:` paths are relative to the Component but not how to leave it; no check reads them. A `test:` path can't leave its Component this way, since the trace check would not resolve it.
- The re-run trial script's `upgrade` case now also compares the README's format part and the instructions section with the plugin's templates.
- Re-run trial, followed by hand: `conform-trial-setup.sh <dir> --from 14`, then `skills/conform/rerun.md`'s "Upgrade" (the spans replaced by a script, and the `CODING_STANDARDS.md` question answered yes in the user's place), then `conform-rerun-check.sh <dir> <before> upgrade`. It failed before the upgrade and passed after it. `rerun.md` needed no change.
- The conventions trial (`/code-review` on a seeded branch) was not run; no criterion asks for it. The browser check and the live-page trial don't apply.
- `bash tests/all.sh --since f3fe531`: the 4 selected suites pass (158 s, over the 120 s budget). `drift-check.test.sh` was not selected.
- **After the branch review.** A pinned `Source:` is read with `git show <sha>:./<path>` from the area file's Component folder (not `docs/requirements/`, where a Component-relative path would not resolve), at the folder's path of that commit if it has moved since. The installed README, the coding standards text, the repo's README and `rerun.md`'s pin step say the same. Rule 2 puts the stories file in the folder the Spec is filed in. Format stays v15, which isn't released.
