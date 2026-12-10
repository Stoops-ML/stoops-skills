# 02: Upgrading from v4 pins bare doc `Source:` entries

Status: resolved
Blocked by: 01

## What to build

A repo conformed at v4 has bare `Source: <path>` entries that point at docs, and they would dangle once the docs are deleted. The `conform` skill's upgrade to v5 appends ` @ <sha>` to each one, using the commit that added that `Source:` line (found with `git log -S`), which is when the doc was read. It targets paths that name a legacy requirements doc, or any doc path when `progress.md` records no list. `conform (derived from code)`, stories files and tickets are left alone. The edits go in the upgrade commit, and the upgrade report lists them.

## Acceptance criteria

- [x] The `conform` skill's upgrade appends ` @ <sha>` to bare doc `Source:` entries, and to nothing else.
- [x] `conform-trial-setup.sh --installed --legacy` builds a v4 repo whose area file has a bare `Source:` to the fixture doc, next to a `conform (derived from code)` entry.
- [x] The `upgrade` case of `conform-rerun-check.sh` checks, when the fixture doc is present:
  - the bare entry now ends in ` @ <sha>`;
  - `git show <sha>:<path>` succeeds;
  - the `conform (derived from code)` entry is unchanged.
- [x] An entry that is already pinned is not pinned twice (the check runs the upgrade's pin rule on a pinned entry; manual if the script can't drive it).
- [x] Trial: upgrade a `--installed --legacy` scratch repo. `conform-rerun-check.sh <repo> <before> upgrade` passes.

## Trial notes

Followed by hand from the repo root: the `conform` skill changed on this branch, so the installed plugin is older, and a nested `claude -p` run is refused in auto mode. Trial repo: `../stoops-trial-legacy-02`, built with `conform-trial-setup.sh ../stoops-trial-legacy-02 --installed --legacy`.

- The fixture is the frozen v1 copy that `--installed` always builds, not a v4 one: the pin rule applies to any upgrade from below v5, and `templates.test.sh` requires `tests/fixtures/` to stay v1. A v1 repo has the same bare doc `Source:` form and no `## Legacy requirements docs` list, so it exercises the "no recorded list" branch.
- The area file (`aut`, committed after the install) has four `Source:` entries: bare `docs/specs/authentication.md` (req-aut-001), `conform (derived from code)` (req-aut-002), the doc already pinned to the initial commit (req-aut-003, the "not pinned twice" case, checked mechanically) and a Spec path under `.scratch/` (req-aut-004).
- Before the upgrade, `conform-rerun-check.sh <repo> 5893a2b upgrade` failed 3 checks (red). Then "Partly conformed" step 1 with "Upgrade": README format span and `CLAUDE.md` section replaced, `CODING_STANDARDS.md` identical, `progress.md` set to v5 and left out of the commit. Pin step: no recorded list, so any bare repo path; `git log -S` gave the `Conform aut` commit, `git show <sha>:docs/specs/authentication.md` succeeded, and only req-aut-001 was pinned. Commit `Upgrade stoops-skills conventions to v5`.
- After: `conform-rerun-check.sh <repo> 5893a2b upgrade` 11/11 ok, including that the sha is the commit that added the line and the three other entries are unchanged.
- `--installed` alone: the check prints "pin checks skipped". `--installed --adrs --legacy` and `--legacy` alone still build.
- Full suite (`tests/all.sh`): every suite passes; `drift-check.test.sh` 168 passed, 0 failed.

### After review

The review (Standards and Spec sub-agents, base `5f0c607`) found, and the follow-up commit fixes:

- **`git log -S` picks the wrong commit for repeated lines.** It matches text, and many requirements share the same `Source:` text, so a requirement added later got the commit of the first one. The rule now uses `git blame --porcelain -L <n>,<n> HEAD` on the line itself, which is what "the commit that added that `Source:` line" means; this departs from the ticket's "(found with `git log -S`)". The fixture adds req-aut-006 in a later commit with the same bare text; `-S` gives `00e5e21` for it, blame gives `3380bc7`, the commit that added it.
- **Stories files could be pinned** in the no-list branch (they live outside `.scratch/`), and "any bare repo path" was wider than "any doc path". The rule now takes bare doc paths that aren't a stories file, Spec or ticket. The fixture adds a stories-file entry (req-aut-005).
- **The version test and the `drafted` file.** Step 4 now reads the version from before item 1 (which has already replaced the marker), and leaves a `drafted` Area's uncommitted file alone, as the file's top guard says, listing it in the report instead.
- **The check no longer re-runs the rule to get its expected sha**: it finds each fixture commit by subject.

Re-trial on `../stoops-trial-legacy-02b` (new fixture): red before (3 fails), then the upgrade by hand with the blame rule pinned lines 14 and 61 only; `conform-rerun-check.sh <repo> 3380bc7 upgrade` 13/13 ok.

Untried: the branch where `progress.md` records a `## Legacy requirements docs` list. A v1 fixture never has one; ticket 03's retire trial (a v5 repo) is where a recorded list meets pinned entries.
