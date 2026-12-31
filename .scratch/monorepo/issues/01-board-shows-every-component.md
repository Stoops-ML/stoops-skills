# 01: The board shows every Component

**What to build:** The Ticket board covers a whole monorepo. It finds every `.scratch/` in the repo by itself, shows a Component's Feature as `<component>/<feature>` and a root Feature by its bare name, groups the printed board by Component, and can be narrowed to a Component or a Feature. It works from any subfolder and writes one page at the repo root. See `.scratch/monorepo/spec.md`.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] Every `.scratch/` under the repo root is found with nothing to configure, including in a Component nested inside another
- [ ] Ignored folders, installed dependencies, nested repos and worktrees are not searched, so a copy of a ticket there never appears
- [ ] A subfolder with `docs/requirements/` and no `.scratch/` is a Component too, and adds no empty Feature to the board
- [ ] The printed board is grouped by Component, root first, and two Features with the same name in different Components stay separate
- [ ] The feature argument takes a Component (all its Features), `<component>/<feature>` (one) or a bare name (every Feature of that name); an unknown one lists what is known
- [ ] Run from a subfolder, the board shows the whole repo and writes the page at the root
- [ ] The page's data and addresses identify a Feature by Component and name, so no two Features or tickets share an address, and each Up next command names its ticket or map by its path from the repo root
- [ ] In a repo with no Components, the printed board and the page's data are unchanged
- [ ] `GLOSSARY.md` defines **Component**, and its Feature and Ticket board entries agree with it
- [ ] The ticket performance suite passes with its bounds no higher, and process starts don't grow with the number of Components
- [ ] The `ticket-board` skill says how to name a Component
- [ ] `bash tests/all.sh --since <base>` passes
