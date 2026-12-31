# 04: Check a format bump, and try an upgrade from the previous version

**What to build:** Whoever bumps the format version learns from the template checks what else the bump needs, and can try the upgrade from the version they just left.

The checks work out the previous version from the current one and require its frozen copies of the installed text, naming what is missing. Today the versions are written into the checks by hand, so a bump that freezes nothing still passes.

The conform trial setup takes `--from <version>` and builds a fully conformed repo as that version left it, from its frozen copies. It replaces `--v12`, so the next bump needs no edit to the script.

**Why:** ticket 02 found the list of things a bump touches in git history, and froze v13 copies that no trial can use.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] With the frozen copies of the previous version missing, or carrying another version, the template checks fail and name what is wrong; the previous version is derived from the current one, not written out (manual: try it with a copy moved aside)
- [ ] `--from 12` builds the repo `--v12` builds today, with no `Paths` column; `--from 13` builds one with the column, as v13 had it (manual: compare the area table and the installed section)
- [ ] `--no-progress` still works with `--from`, and `--legacy` is still refused with it
- [ ] A version without all its frozen copies, such as 8 or 99, stops the setup with a message naming the missing file, and builds nothing (manual)
- [ ] An upgrade run from `--from 13` passes the re-run check's `upgrade` case; if the skill was followed by hand, the ticket's notes say so
- [ ] Every mention of `--v12`, in the trial scripts and the docs, describes `--from`
- [ ] `tests/templates.test.sh` passes
