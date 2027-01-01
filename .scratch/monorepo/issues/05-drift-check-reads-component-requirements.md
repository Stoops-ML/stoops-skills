# 05: The drift check reads Component Requirements

**What to build:** A commit in a monorepo answers for every Area it touches, whichever Component declares it. Each Component's requirements README holds its Area table, with `Paths` relative to the Component; the root README switches the workflow on. See `.scratch/monorepo/spec.md`.

**Blocked by:** 01

**Status:** ready-for-agent

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] The drift check reads the root's and every conformed Component's Area table through the one requirements reader, as one set
- [x] `Paths` in a Component's table are relative to the Component, and an Area can't claim a file outside it
- [x] A file belongs to its nearest conformed Component; a Component without a requirements README counts as part of the one above, or the root
- [x] The root's Areas may own code outside every Component
- [x] Each Area a commit touches answers with its own area file or a trailer, across Components
- [x] A commit that leaves a Component's `Paths` stale, or moves a file out of an Area to an unclaimed path, is denied
- [x] A `restored` or `unchanged (xxx)` trailer finds its Area or requirement in any Component
- [x] An Area code used in two tables denies the commit, naming both
- [x] The "shall" count covers Component area files
- [x] A Component table that can't be read or parsed denies the commit with the reason, and never reads as allow
- [x] A repo with no Components is allowed and denied as before, with the same messages
- [x] The commit path starts no more processes per added Component, and the drift check suite gives the case
- [x] An ADR records Requirements per Component with one install per repo, against a single root folder
- [x] The glossary's Requirements and Area entries agree with it
- [x] `bash tests/all.sh --since <base>` passes

## Trial notes

- Built by Claude in a worktree with `/mattpocock-skills:tdd`, at the seam the Spec's Testing Decisions give for this: the drift check's hook JSON in, allow or deny out. No trial script applies (no change to a skill, template, page or hook registration).
- For tickets 06 and 07: `lib/components.pl` finds the conformed Components and reads every Area table of any number of trees with one `git cat-file`; it is loadable with `require` after `lib/req-reader.pl`. `lib/paths.sh` has `component_of` (the folder a path belongs to), `is_any_area_file` and `matching_by_component` (Component-relative patterns, one git start for each pattern set of the folder that has the most, however many folders).
- `ReqReader::areas` takes the README's folder as a second argument; patterns stay relative to it, and are matched against paths relative to it, so nothing is rewritten and an Area can't reach outside.
- What counts as a Component table that "can't be parsed" (`ReqReader::table_error`): a NUL byte, a merge conflict marker, no `## Areas` section, a row without a leading `|`, or a row that is neither a header, a separator nor `code | name | file.md`. The root's table is read as before, with no such errors.
- A broken Component table at HEAD also denies a commit that changes a source file HEAD has, so it is fixed in a commit of its own.
- Components come from the files git lists, so ignored folders, nested repos and worktrees hold none; `node_modules/` and `bower_components/` are left out by name, as the board does.
- Not covered here: the trace check still reads the root's requirements alone (ticket 07), so until it lands a test or a source comment that cites a Component's requirement is reported as `undefined`. Unclaimed files and Components' `.drift-ignore` and `docs/` are ticket 06.
- `bash tests/all.sh --since df3d467`, on the finished work merged with `feat/monorepo-support` at 6e19304: all 9 selected suites pass, `drift-check.test.sh` with 596 passed, 0 failed. It took 1697 s, over its budget, with other implementers' suites running.
- **After the branch review.** `component_of` hands its result back in `PATHS_owner`, declared at the top of `lib/paths.sh`, and so no longer overwrites a caller's `owner`. `component_dirs` is now `conformed_dirs`. `split_paths` moved from the hook to `lib/paths.sh`, and `ignored_paths` uses it. Covered by the existing `component:` and `owner:` cases.
