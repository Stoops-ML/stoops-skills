# 06: Unclaimed files and exemptions

**What to build:** A changed source file that no Area claims is vouched for only by its own Component's Requirements, and a user no longer writes ignore entries for each Component's tickets and docs. See `.scratch/monorepo/spec.md`.

**Blocked by:** 05

**Status:** ready-for-agent

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] An unclaimed source file is satisfied only by an area file of its nearest conformed Component, or a root one when it is in none, and the deny message says which
- [x] `.scratch/` at any depth is exempt
- [x] Each conformed Component's `docs/` is exempt, and a `docs/` folder elsewhere, such as inside source, is not
- [x] Each Component's drift ignore file applies, with patterns relative to the Component, read from the last commit, and can't exempt anything outside the Component
- [x] The workflow still switches on, and the install commit still passes, when Components are installed with it
- [x] `bash tests/all.sh --since <base>` passes

## Trial notes

- Built by Claude in a worktree with `/mattpocock-skills:tdd`, at the drift check's hook JSON in, allow or deny out. No trial script applies (no change to a skill, template, page or hook registration).
- "Satisfied only by an area file" is read as being about area files: a trailer still answers unclaimed source as before, including an `unchanged (xxx)` or `restored` trailer for an Area of another Component.
- A Component's `.drift-ignore` sees only the files that belong to it, so a parent's patterns stop at a nested Component. The root's `.drift-ignore` still applies to every path.
- A Component's `docs/` is judged by the same tree as ownership: HEAD's for a path HEAD has, the staged one for a new path, so a commit can't exempt an existing file by making its folder a Component.
- For ticket 07: `Components::read` now also gives each tree's `ignores` as [folder, patterns]; `lib/paths.sh` has `in_record_folder` (`.scratch/` at any depth, or a conformed Component's `docs/`).
- `bash tests/all.sh --since 840579b`, on the work merged with `feat/monorepo-support` at 840579b: all 8 selected suites pass, `drift-check.test.sh` with 608 passed, 0 failed. It took 1806 s, over its budget, with other implementers' suites running.
- **After the branch review**, replacing the second note above: a trailer naming an Area of another Component vouched for unclaimed source. A trailer with no scope still covers all unclaimed source; `unchanged (xxx)` and `restored` cover it only in the folder of that Area, read from the table that judges the file (HEAD's for a path it has, else the staged one). A code no table has covers none, also in a repo with no Components. Red, then green: `component: unclaimed: a trailer naming an Area answers only in that Area's folder`. The README, the installed README and rule 5 say so.
