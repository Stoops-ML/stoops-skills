# 03: Two Bash redirections hide what a commit includes

**What to build:** Two commands get past the drift check in `hooks/drift-check.sh`, though they commit files it never looked at. Both were already allowed before ticket 01, whose review found them on 2026-12-25 by running each in a throwaway repo.

- `git commit -m "…" {fd}>out src.py` commits `src.py`, which isn't staged. The parser ends the command at `{`, so it never sees the path.
- `>$(git add src.py; echo out) git commit -m "…"` stages `src.py` and commits it. The words before `git` hide the commit, so it isn't checked at all.

Neither is a form an agent is likely to write by accident.

**Blocked by:** none

**Status:** needs-triage

- [ ] Both commands are denied with message 2 (`tests/drift-check.test.sh`)
- [ ] The commits that the `wrapped:` and `redirection:` cases allow or check are still allowed or checked
