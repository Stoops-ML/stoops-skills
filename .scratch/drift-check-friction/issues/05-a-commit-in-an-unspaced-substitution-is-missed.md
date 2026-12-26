# 05: A commit inside `$(git …` with no space is never checked

**What to build:** `x=$(git commit -m "Add app")` is allowed with no area file and no trailer, though `x=$( git commit -m "Add app")`, with a space, is denied with message 1. In `hooks/drift-check.sh`, see the commit in a substitution whether or not a blank follows the `(`, then check it as usual.

`out=$(git commit -m "…" 2>&1)` is ordinary work, so under `docs/adr/0003-drift-check-is-a-reminder.md` the silent allow is a defect. Found while working ticket 04; it happens at `dbbdbc1`, before that ticket, too.

Seen with `tests/hook-try.sh`, a source file staged:

| Command | Now |
|---|---|
| `x=$(git commit -m "Add app")` | allow |
| `echo "$(git commit -m x)"` | allow |
| `x=$( git commit -m "Add app")` | deny, message 1 |

The likely cause, from reading the parser and not yet confirmed: the `(` after `$` is kept as part of the word, so `x=$(git` is one word, and the next blank cuts it off from `commit`. The double-quoted form is a different path, since quoted text is never split.

**Blocked by:** none

**Status:** needs-triage
