# Components

What `/conform` does differently in a monorepo. Read from `SKILL.md`, `adr-pass.md` and `retire.md`. Terms (Component, Area, Requirements) are in the plugin's `GLOSSARY.md`.

## Rules for every step

- A subfolder with its own `.scratch/` or `docs/requirements/` is a **Component**, and the root is not one. It is **conformed** when it has a `docs/requirements/README.md`, which holds its Area table only. A file belongs to the nearest conformed Component above it, or to the root, so a Component nested in another takes its files out of the outer one.
- No list of Components is recorded: the conformed ones are the folders `git ls-files -- ':(top,glob)**/docs/requirements/README.md'` lists, the root's README aside.
- Everything written in a Component's table, area files and `.drift-ignore` is relative to the Component: `/src/auth/` in `packages/api` is `packages/api/src/auth/`. `Paths` and ignore patterns reach nothing outside it.
- Area codes are unique across the repo. Area file names are unique within a folder.
- Besides the exempt paths of step 2 of `SKILL.md` (its patterns read from the repo root), each conformed Component's `docs/` is exempt. A `docs/` folder anywhere else, such as one inside source, is source.
- To list what a pattern of a Component matches, put the folder in front of it: `MSYS_NO_PATHCONV=1 git ls-files -c -i --exclude='/packages/api/src/auth/'`, and for a pattern with no `/` before its end (`*.gen.ts`), `--exclude='/packages/api/**/*.gen.ts'`. Leave out the files of a Component nested inside.

## Find and propose

On a first run, before any Area is proposed. A candidate is a subfolder that any of these names:

1. **Workspace manifests**, each member folder: `workspaces` in `package.json`, `pnpm-workspace.yaml`, `lerna.json`, `[workspace] members` in `Cargo.toml`, `[tool.uv.workspace]` in `pyproject.toml`, `go.work`, `<modules>` in `pom.xml`, `settings.gradle`, a `.sln`, and their like.
2. **Subfolder manifests**: a tracked `package.json`, `pyproject.toml`, `Cargo.toml`, `go.mod`, `pom.xml`, `build.gradle`, `*.csproj`, `composer.json`, `Gemfile` or the like below the root, in a workspace or not.
3. **`.scratch/` and `docs/requirements/` folders** in subfolders: `git ls-files --cached --others --exclude-standard -- ':(top,glob)*/**/.scratch/**' ':(top,glob)*/**/docs/requirements/**'`.

Never propose an ignored folder, an installed dependency (`node_modules/`, `bower_components/`), or a nested repo or worktree. Leave vendored, generated, fixture and example folders off the list, and say which you left off and why.

A subfolder that already has a `docs/requirements/README.md` holds someone's own file where the install would write, and the drift check would read it as an Area table. Show it, and stop until the user has moved or renamed it. Never overwrite it.

Show the list: each folder and what named it. Say that a folder removed from it gets no Requirements, so its code belongs to the folder above it. The user adds and removes until they approve. Write nothing yet.

When nothing names a subfolder, say nothing about Components and carry on as for a single-part repo: the rest of this file doesn't apply.

## Proposing Areas (steps 2 to 4 of `SKILL.md`)

- Propose the Areas of each Component on the list, and the root's. Behaviour goes in the Component that carries it out, also when it spans Components, and at the root only when two or more carry it out jointly. The root also takes the code outside every Component. A folder with no source of its own has no Areas.
- Check coverage folder by folder: every non-exempt tracked path is in exactly one Area of the folder it belongs to, or in that folder's ignored list.
- Show one table with a Component column (the root's rows marked as such), paths relative to the Component, and the ignored list the same way.
- A `.drift-ignore` pattern (step 3), and each path of the ignored list, goes in the file of the folder the path belongs to, relative to it.
- Legacy ID patterns are one list for the repo (step 4). In every Component, as at the root, draw no legacy requirements doc from `.scratch/`, `docs/requirements/`, `docs/stories/`, `docs/adr/` and `docs/agents/`. Record each doc by its path from the repo root.

## Install (step 5 of `SKILL.md`)

One commit, `Install stoops-skills Requirements conventions`, holds the root's install and every Component on the list, so the drift check switches on for the whole repo at once. Its body names each Area with its Component. The instructions section, `CODING_STANDARDS.md` and `.scratch/conform/progress.md` are the root's alone. For each Component also write:

- `<component>/docs/requirements/.drift-ignore`: a header comment saying what the file is for (gitignore-syntax patterns, relative to this folder, that the drift check skips), its approved patterns, then its own `# conform: pending areas` block, last, listing its Areas. With no Areas, no block.
- `<component>/docs/requirements/README.md`, from `${CLAUDE_PLUGIN_ROOT}/templates/component-requirements-readme.md`: one table row per Area of the Component, as at the root. With no Areas, remove the whole `{{AREA_ROWS}}` line.

The root README and `.drift-ignore` hold the root's Areas only. When the root has none, remove its `{{AREA_ROWS}}` line and write no pending block; the file still exists. Write every Component's files before the root README, which switches the drift check on. If anything fails before the commit, delete these files too.

In `progress.md`, the Areas of all folders are one numbered list in the agreed order. An Area of a Component has a `component:` line after its `paths:` line, holding the folder from the repo root; the paths stay relative to it.

## ADR pass (step 8)

The pass covers the root's `docs/adr/` and `<component>/docs/adr/` for every conformed Component, plus any subfolder that only has a `.scratch/` (`git ls-files --cached --others --exclude-standard -- ':(top,glob)*/**/.scratch/**'`). Each folder is numbered on its own: its highest number, its duplicates and its next free number are nobody else's, and no ADR moves from one folder to another. Skip the pass only when none of these folders has a `docs/adr/`. Everything in `adr-pass.md` is done per folder, then shown as one list of paths from the repo root and committed as one commit.

## Retire (step 9)

The step covers the whole repo, by "Rules for every step": listed docs may sit in any Component, "the area files" in `retire.md` are those of the root and of every Component, and `docs/requirements/` and `docs/adr/` are the root's and each Component's. Step 1 draws candidates by the same rule in every folder, and reads a Component's `Source:` paths from that Component. `progress.md`, the list and the follow-ups ticket stay at the root, which records every path from the repo root. Paths written in a Component's area files are relative to it.

At "Answers", `ADR` is the root's and `ADR (<component>)` is a Component's: propose the Component whose code the decision is about, and the root when it is about two or more. An `ADR (<component>)` answer goes in `<component>/docs/adr/`, numbered in that folder as "ADR pass" says.
