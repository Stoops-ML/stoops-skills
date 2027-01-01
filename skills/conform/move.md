# New Components and the move

On a re-run: offer each Component that is not conformed, and move the Areas whose code is in one into it. A root-only install is the case where none is conformed yet. Read from `rerun.md`, which says when. Also read "Rules for every step", "Find and propose" and "Proposing Areas" in `${CLAUDE_PLUGIN_ROOT}/skills/conform/components.md`.

## Offer

Find the candidates as "Find and propose" says and leave out the conformed ones. With none left, say nothing and go on with the re-run. Otherwise show them, and let the user edit and approve the list. Write nothing until they have approved the list and the plan below. A folder left off stays part of the folder above it, and is offered again on the next re-run.

## Plan

Run `bash ${CLAUDE_PLUGIN_ROOT}/lib/trace-check.sh` and keep its findings: the move must leave no more than these.

An Area's **target** is the folder its code belongs to once the approved folders are conformed. Go by every tracked, non-exempt file its `Paths` match (a pending Area with no `Paths` cell: its lines in the pending block). An Area with no code, and a retired Area, stays at the root.

- **One folder holds it all**: that folder is the target.
- **It spans folders** (two Components, or a Component and the code outside every one): show the files by folder and ask. The user either
  - **splits** it: the code and every requirement stay with one part, in that part's folder, and each other part becomes a new `pending` Area with a new code in its folder, with no requirements until it is drafted. Its code is then not checked until it is reviewed; say so.
  - or leaves it at the root. A root Area can't claim a file of a conformed Component, so the folders it reaches are then not conformed: take them off the list, and judge the other Areas again.

These also keep an Area where it is. Say which applies:

- **A test outside the target.** A `test:` path is read from the Component and can't reach out of it. When a live requirement of the Area names a test outside its target (in a split, the part that keeps the requirements), the Area stays at the root, unless the user first moves that test into the target, in a commit of its own.
- **A finding in its area file.** The drift check would read a finding in a moved file as a new one and deny the commit. Fix it first, in a commit of its own, or the Area stays.
- **A `drafted` Area.** Finish its review (step 6 of `SKILL.md`) first.

Code in an approved folder that no moved Area claims needs an owner there: propose new `pending` Areas for it, or ignore it. Check coverage folder by folder, as "Proposing Areas" says.

Show one table of every Area: code, name, current paths, **target**, and the paths as they will be written, plus the new Areas, the folders to be conformed and the ignore patterns that move. Wait for the answer before writing anything. The user may change targets, splits and the list; check the plan again after each change.

## Decline

When the user declines the list or the plan, write nothing: the install stays as it is. Go on with the re-run.

## Move

Stop first if the working tree has uncommitted changes to a file the move writes or moves: ask the user to commit or stash them.

1. **Record the plan** in `.scratch/conform/move.md`: the folders to conform, each Area with its target and new paths, the new Areas, and the ignore patterns that move. It is never committed.
2. **Each approved folder**: write `<component>/docs/requirements/.drift-ignore` and `README.md` as "Install" in `components.md` does. A `README.md` already there holds someone's own file: "Find and propose" says to stop.
3. **Each Area that moves**:
   - its table row goes from the root README to the Component's, with `Paths` relative to the Component (`/packages/api/src/auth/` becomes `/src/auth/`). An empty cell stays empty.
   - its area file moves with `git mv` to `<component>/docs/requirements/`, under the same name. No Requirement ID changes, and no statement: only the paths written in the file do.
   - in the file, rewrite each path to be read from the Component: every `test:` path (`packages/api/tests/x.py` becomes `tests/x.py`), every path in a `Source:` value, `../` leading out of the Component (a stories file at the root gains `../../` in `packages/api`, and `<path> @ <sha>` keeps its sha), and any path in a Verification criterion or a Rationale link. A `Source:` of `conform (…)` or `fix: …` is not a path.
   - a `pending` Area's lines go from the root's pending block to the Component's, rewritten the same way. A block left with no Area goes, heading and all.
4. **The other `.drift-ignore` patterns** of the root: one anchored inside a Component (`/packages/api/generated/`) moves to that folder's file, above its pending block, with its comment, rewritten relative. One that applies everywhere (`*.gen.ts`) stays, and one that only covers a newly conformed folder's `docs/` is dropped, since that is now exempt.
5. **Links** in tracked Markdown, outside `.scratch/`, that point to a moved area file, or from one to elsewhere: fix them.
6. **`.scratch/conform/progress.md`**, when it exists: each moved Area's `paths:` line as its table now has it, and a `component:` line after it. Add the new Areas as `pending`.
7. **Check.** `bash ${CLAUDE_PLUGIN_ROOT}/lib/trace-check.sh` reports nothing that it didn't before. Every non-exempt tracked path is in one Area of its folder or ignored there.
8. **Commit** it all as one commit, `Move Requirements into Components`, with a body naming each Area with its Component (a run that moves none: `Conform new Components`). Stage with `git add` in one command, naming the folders and `progress.md` but not `move.md`, and run `git commit -m` in a separate one, with no paths and no `-a`. Nothing staged is source, so it needs no trailer. Then delete `.scratch/conform/move.md`.

## Resume

`.scratch/conform/move.md` means a move was cut short: say so, and show its plan. If `HEAD` already holds the move, delete the file and go on. Otherwise the user says whether to finish or drop it.

- **Finish**: do steps 2 to 8 again from the recorded plan. Make each file from `HEAD`'s copy of what it comes from (`git show HEAD:<path>`), so a step already done comes out the same. Where a file holds a change that is not the move's, show it and ask.
- **Drop**: with the user's yes, put the files the plan names back to `HEAD`, delete the new ones and `move.md`, and go on as declined.
