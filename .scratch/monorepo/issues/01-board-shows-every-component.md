# 01: The board shows every Component

**What to build:** The Ticket board covers a whole monorepo. It finds every `.scratch/` in the repo by itself, shows a Component's Feature as `<component>/<feature>` and a root Feature by its bare name, groups the printed board by Component, and can be narrowed to a Component or a Feature. It works from any subfolder and writes one page at the repo root. See `.scratch/monorepo/spec.md`.

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] Every `.scratch/` under the repo root is found with nothing to configure, including in a Component nested inside another
- [x] Ignored folders, installed dependencies, nested repos and worktrees are not searched, so a copy of a ticket there never appears
- [x] A subfolder with `docs/requirements/` and no `.scratch/` is a Component too, and adds no empty Feature to the board
- [x] The printed board is grouped by Component, root first, and two Features with the same name in different Components stay separate
- [x] The feature argument takes a Component (all its Features), `<component>/<feature>` (one) or a bare name (every Feature of that name); an unknown one lists what is known
- [x] Run from a subfolder, the board shows the whole repo and writes the page at the root
- [x] The page's data and addresses identify a Feature by Component and name, so no two Features or tickets share an address, and each Up next command names its ticket or map by its path from the repo root
- [x] In a repo with no Components, the printed board and the page's data are unchanged
- [x] `GLOSSARY.md` defines **Component**, and its Feature and Ticket board entries agree with it
- [x] The ticket performance suite passes with its bounds no higher, and process starts don't grow with the number of Components
- [x] The `ticket-board` skill says how to name a Component
- [x] `bash tests/all.sh --since <base>` passes

## Trial notes

- Built by Claude in a cloud session with `/mattpocock-skills:implement` followed by hand from mattpocock-skills v1.3.1 (the tag CI pins), at the seams the Spec's Testing Decisions agree: the board script's command line and the ticket performance suite.
- Components are found with one `git ls-files --cached --others --exclude-standard` run from the repo root, which lists neither nested repos nor worktrees and drops ignored files; `node_modules/`, `bower_components/`, `.venv/` and `venv/` are left out by name as well, for repos that don't ignore them. The root's own `.scratch/` is still read by its glob, as before, so a repo whose `.gitignore` covers `.scratch/` loses nothing. Outside a git repo the board reads the root alone.
- The board now starts one process (git) where it started none, so the refresh hook's rewrite would have gone from 5 starts to 6, over its bound. To keep the bound at 5, `rewrite` in `lib/board-rewrite.sh` looks for changes made during the rewrite itself, in perl, once the claim is let go, and returns 3 when it finds one; the hook rewrites again on 3 instead of starting a second `find`. What counts as a change is the same as `find_changed`.
- The perf suite now adds as many Components as Spec-only features (each with a ticket, Requirements and a nested Component), so a start per Component fails it. Counts at 25 and 50 tickets: `board --all` 1 (bound 2), `board --html` 3 (bound 5), hook rewrite 5 (bound 5).
- New `components` section in `tests/ticket-board.test.sh` (19 cases, 17 of which fail on the old board). Existing cases are unchanged, which covers "no Components, output and data unchanged".
- The browser check (`tests/page-check.sh`) was not run: this environment has no Chrome. Feature names now hold `/` in a monorepo; the page encodes them with `encodeURIComponent` in every address, so `#/feature/app%2Falpha` and `#/ticket/app%2Falpha/01` stay distinct from the root's `alpha`. Grouping the page by Component is ticket 02.
- `bash tests/all.sh --since f5d63e1`: every selected suite passes but one case of `board-refresh.test.sh` ("nothing beside the page can be written"), which fails on `main` too in this environment because its shell runs as root, and root can write a read-only file. Run as a non-root user, that case passes.
- Reviewed with `/mattpocock-skills:code-review f5d63e1`, Standards and Spec sub-agents in parallel. Fixed in the follow-up commit: Components were sorted bytewise, so `app-x` came between `app` and `app/sub`; they now sort with `/` first, so a nested Component follows its own (case added). The two copies of the insertion sort became `sort_paths`; the rewrite's "changed again" code is named (`rewrite_again`); the unknown-name list is one loop; the shown root has its own name; the script states its bash 4.4 floor. `.venv/` and `venv/` are no longer left out by name, since a venv ignores itself.
- Left as they are, on purpose: the printed board groups by order and the `<component>/` prefix, with no heading per Component, so a repo with no Components prints as before. A name that matches both a Component and a Feature shows both. A Component's `.scratch/` that `.gitignore` covers is not read, as the Spec says of ignored folders, while the root's is always read, as before.
- Until ticket 04, the refresh hook still looks for changes in the root's `.scratch/` only, so an open page is rewritten for a Component's change only when something at the root changes too.
