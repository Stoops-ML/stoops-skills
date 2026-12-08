# 02: Upgrading from v4 pins bare doc `Source:` entries

Status: ready-for-agent
Blocked by: 01

## What to build

A repo conformed at v4 has bare `Source: <path>` entries that point at docs, and they would dangle once the docs are deleted. The `conform` skill's upgrade to v5 appends ` @ <sha>` to each one, using the commit that added that `Source:` line (found with `git log -S`), which is when the doc was read. It targets paths that name a legacy requirements doc, or any doc path when `progress.md` records no list. `conform (derived from code)`, stories files and tickets are left alone. The edits go in the upgrade commit, and the upgrade report lists them.

## Acceptance criteria

- [ ] The `conform` skill's upgrade appends ` @ <sha>` to bare doc `Source:` entries, and to nothing else.
- [ ] `conform-trial-setup.sh --installed --legacy` builds a v4 repo whose area file has a bare `Source:` to the fixture doc, next to a `conform (derived from code)` entry.
- [ ] The `upgrade` case of `conform-rerun-check.sh` checks, when the fixture doc is present:
  - the bare entry now ends in ` @ <sha>`;
  - `git show <sha>:<path>` succeeds;
  - the `conform (derived from code)` entry is unchanged.
- [ ] An entry that is already pinned is not pinned twice (the check runs the upgrade's pin rule on a pinned entry; manual if the script can't drive it).
- [ ] Trial: upgrade a `--installed --legacy` scratch repo. `conform-rerun-check.sh <repo> <before> upgrade` passes.
