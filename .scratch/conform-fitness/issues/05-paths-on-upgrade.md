# 05: Conformed repos get paths on upgrade

**What to build:** A repo conformed before ownership gets the paths column through the upgrade, filled only with paths its owner approves, even when the progress file is gone. Spec: `../spec.md` (stories 13, 14).

**Blocked by:** 03 (Each Area answers for its own source).

**Status:** ready-for-agent

- [ ] The upgrade proposes paths for each Area, checks that no path has two owners, and writes only approved ones
- [ ] It works with and without a progress file
- [ ] Retired Areas get no paths
- [ ] Declined or unapproved paths are left empty, and the drift check behaves as before for them
- [ ] A re-run trial from the previous version passes its checker
