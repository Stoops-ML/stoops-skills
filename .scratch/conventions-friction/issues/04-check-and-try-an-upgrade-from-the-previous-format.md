# 04: Check a format bump, and try an upgrade from the previous version

**What to build:** Whoever bumps the format version learns from the template checks what else the bump needs, and can try the upgrade from the version they just left.

The checks work out the previous version from the current one and require its frozen copies of the installed text, naming what is missing. Today the versions are written into the checks by hand, so a bump that freezes nothing still passes.

The conform trial setup takes `--from <version>` and builds a fully conformed repo as that version left it, from its frozen copies. It replaces `--v12`, so the next bump needs no edit to the script.

**Why:** ticket 02 found the list of things a bump touches in git history, and froze v13 copies that no trial can use.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [x] With the frozen copies of the previous version missing, or carrying another version, the template checks fail and name what is wrong; the previous version is derived from the current one, not written out (manual: try it with a copy moved aside)
- [x] `--from 12` builds the repo `--v12` builds today, with no `Paths` column; `--from 13` builds one with the column, as v13 had it (manual: compare the area table and the installed section)
- [x] `--no-progress` still works with `--from`, and `--legacy` is still refused with it
- [x] A version without all its frozen copies, such as 8 or 99, stops the setup with a message naming the missing file, and builds nothing (manual)
- [x] An upgrade run from `--from 13` passes the re-run check's `upgrade` case; if the skill was followed by hand, the ticket's notes say so
- [x] Every mention of `--v12`, in the trial scripts and the docs, describes `--from`
- [x] `tests/templates.test.sh` passes

## Notes

- The hand-written `format version is v14` check is gone too: a bump now needs no edit to the checks. `SKILL.md`'s progress example and the previous version's frozen copies are what it must update.
- Tried by moving each v13 copy aside, and by putting the v12 README in the v13 one's place: each run failed and named the file.
- `--from 12`, with and without `--no-progress`, built files identical to the old `--v12`. `--from 13` has the `Paths` column, with the retired Area's cell empty, and its installed section matches the frozen one.
- `--from 8`, `99`, `1` and `14` stopped, naming the missing file, and built nothing.
- Upgrade trial: the `conform` skill was followed by hand (its Upgrade steps applied by a script) on a `--from 13` repo; `conform-rerun-check.sh <repo> <before> upgrade` passed.
