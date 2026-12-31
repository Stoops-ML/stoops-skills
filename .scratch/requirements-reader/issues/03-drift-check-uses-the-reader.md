# 03: The drift check reads Areas and requirements through the reader

**What to build:** The drift check parses no requirements file format itself: the "shall" check, Area ownership and the `restored` lookup all go through the requirements reader. A `restored` ID must head an active requirement in the area file that the Area table of the same tree gives for its code, and its number may have any number of digits. See the spec (`../spec.md`).

**Blocked by:** 01, 02

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] The separate Area table program and the drift check's own heading search are gone
- [ ] A `restored` ID whose heading is in an area file other than the one the Area table gives for its code is denied
- [ ] When no tree holds the ID and an area file couldn't be parsed, the deny message gives the parse error; finishing a merge, the other parent is still tried first
- [ ] A `restored` trailer can't name a requirement or Area that the same commit adds
- [ ] A `restored` ID with a number that isn't three digits is accepted
- [ ] A missing, unreadable or cut-short reader blocks the commit, as the other program files do
- [ ] Every other commit is allowed or denied as before, with the same messages; the only new or changed expectations in the suite are for the behaviour changes above
- [ ] A commit without a `restored` trailer starts no more processes than before
- [ ] `bash tests/all.sh --since <base>` passes
