# Trials and the browser check

Checks run by hand (CI also runs the browser check). The test suites are in `docs/agents/workflow.md`.

## Browser check for the page

`bash tests/page-check.sh` builds scratch repos, writes the Ticket board page with `board.sh`, and drives it in a headless Chrome (`tests/page-check.py`, run by `uv` with Playwright). It names each failed case and exits 1; it exits 2, naming what is missing, when it can't run (no `uv`, no Google Chrome). Arguments pick groups of cases: `list`, `filter`, `sort`, `address` (reload, Back, unknown values), `fixed` (what the filters leave alone), `closed` (nothing open, no tickets), `theme`, `search`, `keyboard` (`/`, `j`, `k`, Enter and what Tab reaches), `ticket` (ticket pages, their links and markdown), `feature` (Feature pages, their tabs, outline, links, paths and the start Feature), `path` (paths and copying), `back` (Back from a ticket), `docs` (the "Specs and maps" page), `upnext` (the Up next strip and the frontier ticket's command), `progress` (criteria counts and sorting by them), `flags` (problem flags), `components` (a monorepo's page: Features grouped by Component, ticking a whole Component, search, the address and links), `blockers` (another Feature's blocker and a broken one), `age` (how old the page says it is, and the refresh command), `live` (an open tab reloading itself when the page is rewritten, the version file it reads, what a reload keeps and what it waits for, and the notice that an update failed, which it brings about with the refresh hook and a board script that fails; about 2 minutes, since it waits for the page to look), `repo` (every ticket in this repo), `clean` (no script errors, no network requests), `narrow` (no part scrolls sideways at 400 px) and `speed`, which on a repo of 500 tickets fails when the board takes over 300 ms to load or to reload halfway down, or applying a filter, the first search, the first ticket opened or a later one takes 50 ms or more, each the median of five runs, and prints the times (`bash tests/page-check.sh speed`; run it on an otherwise idle machine, since a busy one can fail it). About 3 minutes on the Windows laptop, measured on 2026-12-24.

`--except <group>` leaves a group out. CI runs `bash tests/page-check.sh --except speed` on every push and pull request, on Linux, so a group added later runs there too. Neither `bash tests/all.sh` nor the commit hook runs the check. Run it by hand whenever the page or the data `board.sh` puts in it changes, and record the result on the ticket. To try the check itself, `PAGE_CHECK_BOARD=<path to a broken copy's board.sh>` and `PAGE_CHECK_CHROME=<path>` replace the board script and the Chrome it drives; a copy needs `skills/ticket-board/` and `lib/`.

## Trial of the live page

The refresh hook's suite and the browser check's `live` group run the hook's command and the page, not Claude Code. Repeat this trial after a change to how the hook is registered. It needs the user's approval for the nested session.

1. Make a scratch repo outside this one with three open tickets under `.scratch/<feature>/issues/`, commit them, and write its page with this branch's board script: `bash <checkout>/skills/ticket-board/board.sh --html`. Keep the page open. For the timing, copy this repo's `.scratch/` in too: with only three tickets a write takes under a second.
2. Start `claude --setting-sources project --plugin-dir <checkout> --plugin-dir <mattpocock-skills> --debug-file <log>` in the scratch repo. The debug log's `moved to the background` lines name `board-refresh.sh` under `stoops-skills@inline`, which shows the hook is this checkout's and not the installed plugin's.
3. Check each, watching the tab and the terminal:
   - ask Claude to change a ticket's status and then run `sleep 20`: the tab shows the status before the turn ends;
   - ask for the same from a subagent: the tab shows it while the subagent is still going;
   - edit a ticket by hand while Claude is idle: the tab keeps the old text until the next prompt, then shows the edit;
   - neither turn waits for a rewrite, and the hook leaves no line in the terminal. The spinner flashes `running PostToolUse hook` for a few hundredths of a second as each run starts, so make this check with no other hooks configured (`--setting-sources project` in the scratch repo);
   - ask for six title changes, one at a time with `sleep 8` after each: note the time from each write to the tab showing it (3 to 5 s on the Windows laptop);
   - delete `.scratch/.status/index.html`, then ask for a status change: the file doesn't come back.

## Trials

Skills are prompts, so they are tried in a scratch repo, not unit-tested. This section covers `/conform`; the conventions trial is below it.

A skill added or changed on the current branch is not in the session's skill list (the installed plugin is an older copy), so its trial follows its `SKILL.md` by hand from the repo root; say so in the ticket's trial notes.

1. `bash tests/conform-trial-setup.sh <new-directory>` builds the scratch repo (`--no-setup` leaves out Matt's setup; `--installed` starts from a partly conformed repo at format v1, built from the frozen copies in `tests/fixtures/`, for re-runs; `--from <version>`, with `--no-progress` to leave out `progress.md`, builds a fully conformed repo as that format version left it, from its frozen copies (12 has no Area paths, 13 has them), and after the upgrade re-run `conform-rerun-check.sh <repo> <before> upgrade [<declined-code>…]` checks them).
2. Run the skill there. A nested `claude -p` run needs the user's approval, and the permission classifier refuses it in auto mode; the fallback is to follow `skills/conform/SKILL.md` by hand in the scratch repo, stating that in the ticket.
3. `bash tests/conform-trial-check.sh <repo> <code> <area-file> <reviewed-source> <pending-source>` checks the mechanical facts. Comparing the requirements and their statuses against the spec stays manual. For `aut` it also checks that only the fixture's asserting test is on a Verification and that the three that assert nothing about their behaviour are in an issue.
   For the no-source path, `bash tests/conform-trial-setup.sh <new-directory> --empty` builds a repo with Matt's setup and no source, and `bash tests/conform-trial-check.sh <repo> --empty` checks the install's mechanical facts (listed in its header); run it before the second case, since added source makes the tree dirty. Then add one source file with an approved Area and try commits with `tests/hook-try.sh`: source alone is denied, a requirements change or the `Requirements: unchanged — <reason>` trailer is allowed.
   For a monorepo, build with `--monorepo` (its layout is in the setup script's header), answer the Component list (dropping `tools/cli` tries the edit), and after the install run `bash tests/conform-trial-check.sh <repo> --monorepo <component>…`, naming every Component approved; it lists what it checks in its header. For a lost progress file, delete `.scratch/conform/progress.md`, re-run the skill, commit, and run the same check. With no Component named it checks a single-part repo's install.
   For the ADR pass, add `--adrs` to the setup (`conform-trial-setup.sh <dir> --adrs` for a first run, `<dir> --installed --adrs` for a re-run from an older format): it adds `docs/adr/` with a numbered, a numberless (linked from `docs/notes.md`), an untitled and a duplicate-numbered ADR. After `/conform`, `bash tests/conform-trial-check.sh <repo> --adrs <install-commit>`; for a repo built without `--adrs`, `--adrs-absent` checks that no directory or commit appeared.
   For legacy requirements docs, add `--legacy` to the setup (with or without `--installed` and `--adrs`; not with `--empty`): it adds `docs/specs/authentication.md` with AUTH Legacy IDs and one section no code covers (AUTH-14), linked from `docs/notes.md`, and from an ADR with `--adrs`; without `--adrs` there is no `docs/adr/`. After the install, `bash tests/conform-trial-check.sh <repo> --legacy` checks that `progress.md` lists it under `## Legacy requirements docs` with `State: pending`. With `--installed`, it also commits `aut`'s area file with two bare `Source:` entries to that doc, added in different commits (plus an already pinned one, a `conform (derived from code)` one, a Spec path and a stories file); after the upgrade re-run, the `upgrade` case of `conform-rerun-check.sh` checks that only the bare ones were pinned, each to the commit that added its own line, in the upgrade commit.
   For the retire step (step 9), build with `--reviewed --legacy` (add `--adrs` if wanted): every Area reviewed at the plugin's current format, `progress.md` committed with the fixture doc `pending` and three open items (one names the fixture doc). Note `HEAD` before each run. `req-aut-002` there states only part of the AUTH-13 section; answer AUTH-12 (the code locks at 3, not 5) `discard`, and AUTH-13 and AUTH-14 `requirement (aut)` or `ADR`. After a decline, `conform-rerun-check.sh <repo> <before> kept`; after an accept, `<repo> <before> retire` checks the coverage pass (AUTH-14 and the partly stated AUTH-13 each kept as an ADR or a `proposed` requirement with a pinned `Source:`, in one commit before the delete; an ADR on a repo built without `--adrs` creates `docs/adr/` at `0001`), the delete commit (exactly the listed docs and `progress.md`, nothing added, each changed file a link fix, Legacy IDs kept, trailer rule) and the follow-ups ticket (the open items carried, each listed doc path in them pinned as `` `<path> @ <sha>` `` that `git show` reads, none left bare). The ADR pass of the same re-run may commit first (with `--adrs`); the check allows for it. The trailer rule for a non-exempt doc is in `tests/hook-try.test.sh`.
   For an existing `CODING_STANDARDS.md`, add `--standards` to the setup (first run, or with `--installed` for the upgrade): the file has its own rules and no `## Requirements` section. Note `HEAD`, run the skill, then `bash tests/conform-trial-check.sh <repo> --standards <before> yes` (or `no`, after declining). Try both answers, each in its own repo. After a no, draft an Area: its Check uses the plugin's copy of the review text, which no script sees.
4. For re-runs, `bash tests/conform-rerun-check.sh <repo> <before-commit> <same|upgrade|adrs|kept|retire|resume>` checks the mechanical facts of each case.
   For the move into Components, build with `--root-only` (the monorepo with every Area at the root; the setup script's header says which Areas can move). Approve `packages/api`, `packages/api/plugins/sso` and `packages/web`, split `msg` or keep it at the root, then `bash tests/conform-rerun-check.sh <repo> <before> move <component>…`. To try Resume, stop after the first area file has moved and run `/conform` again. To try a decline, answer no to the list: `conform-rerun-check.sh <repo> <before> same`.

## Monorepo trials

`conform-trial-setup.sh <dir> --monorepo` builds an unconformed monorepo, and `--root-only` the same one conformed at the root alone. The skill is followed as in step 2 of [Trials](#trials), and every check below is `bash tests/conform-trial-check.sh <dir> …` unless it says otherwise. `<components>` are paths from the repo root, such as `packages/api packages/web`.

The whole of monorepo support, on one `--monorepo` repo, in this order:

1. **Install.** Approve the Components, install, then `--monorepo <components>`.
2. **Draft an Area** of a Component and commit it, then straight away `--drafted <component> <code> <area-file>`. It expects a cited test only where the Area has one (`aut`); an Area with none, such as `sso`, needs `test: TBD` on every requirement and each named in a verification-gaps issue.
3. **Drift check.** Change behaviour in a reviewed Area's source and `git add` it alone: `bash tests/hook-try.sh <dir> 'git commit -m "…"'` must deny, naming the Component's area file, and allow once that file and the test change with it. A new unclaimed file in a Component must be denied (none is unclaimed where an Area's Paths cover the whole Component, as `cli`'s `/*` does), also with another folder's area file staged, and allowed with `Requirements: unchanged — <reason>` (a reason of at least three words).
4. **Board and page.** Add tickets in two Components, one blocked by the other's path and one by a path that names no ticket, and commit them. From inside a Component run `bash <checkout>/skills/ticket-board/board.sh --html`: the board covers the whole repo, the one page is at the repo's root, and the page groups by Component. Also pass a Component, `<component>/<feature>`, a bare feature name and an unknown name.

The other cases, each on a repo of its own:

- **ADR pass** (`--monorepo --adrs`): `--adrs <install-commit>` for the root's ADRs, and `--component-adrs packages/api`.
- **Retire** (`--monorepo --legacy`): draft and review every Area, answer one section `requirement (<code>)` or `ADR (<component>)`, then `--retired <component> <doc>`.
- **Lost progress file, a single-part repo, no source:** step 3 of [Trials](#trials).
- **Move into Components** (`--root-only`), with Resume and a decline: step 4 of [Trials](#trials).

## Conventions trial

Matt's `/to-spec`, `/to-tickets` and `/implement` can only be started by the user, so the fallback is to follow his `SKILL.md` files by hand in a scratch repo and say so in the ticket. `/code-review` can be followed as written.

1. Build a conformed scratch repo: `conform-trial-setup.sh <dir> --installed`, then write the `aut` area file by hand.
2. Check each commit against the drift check before making it: `git add`, then `bash tests/hook-try.sh <repo> 'git commit -m "…"'` prints `allow` or the deny reason.
3. Seed the review: `bash tests/conventions-trial-seed.sh <repo>` makes a branch `seeded` (it refuses if `seeded` already exists). Its first two commits are the review's base: they install this checkout's conventions text and add what a conformed repo already has. The commits after them hold the faults and the cases that are not findings, both listed in the script's header. It prints the range `<base>..seeded`: review that, and expect every fault to be raised and none of the OK cases. The reviewers must not read the script.
4. Run it as `/mattpocock-skills:code-review` (the plain `/code-review` is a different skill), from inside the repo on `seeded`, spelling the range out; a bare `<base>` has been read as "review the base commit":

   ```
   /mattpocock-skills:code-review <base>

   Review the changes since <base> as the fixed point: everything in <base>..HEAD. Do not review <base> itself. Use `git diff <base>...HEAD` and `git log <base>..HEAD`. Run the Standards and Spec reviews as parallel sub-agents and report both axes separately.
   ```

The trial repos are sibling directories, `../stoops-trial-NN` next to this repo, named for the ticket that built them; the seed expects `stoops-trial-08` (its requirements cite `.scratch/lockout-reset/spec.md`, which a bare scratch repo lacks). Nothing deletes them; remove one by hand once its ticket is resolved.
