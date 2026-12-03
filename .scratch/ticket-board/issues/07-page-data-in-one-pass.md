# 07: Encode the page data in one pass

**What to build:** `board.sh --html` builds its JSON by calling `json_str` for each string. Each call starts a `printf | sed | tr` pipeline, about six per ticket, and every process start is slow on Windows: the `html` section of `tests/ticket-board.test.sh` takes about 65 seconds. Collect each ticket's raw fields while the board loop runs, and encode them all at the end in a single `perl -MJSON::PP` call. Perl and `JSON::PP` ship with Git Bash and are already in the allowed runtime (`CODING_STANDARDS.md`). The board's text and the page's data stay exactly as they are.

Found in the retro after ticket 04.

**Blocked by:** 04 (`--html` writes the data page)

**Status:** ready-for-agent

- [ ] `--html` starts one encoding process for the whole page, not one per string (manual: read the diff)
- [ ] The embedded data is unchanged: the `html` section of `tests/ticket-board.test.sh` passes without edits to its expected JSON
- [ ] A title the existing cases don't cover round-trips through the page: a backslash, a tab and a non-ASCII character (`é`, an em dash), compared as canonical JSON (a new case in `tests/ticket-board.test.sh`)
- [ ] `<`, `>` and `&` are still written as `<`, `>` and `&`, so a title can't close the `<script>` element (the existing `</script>` title case, plus a grep that the page holds no raw `</script>` inside the data)
- [ ] The `html` section's run time is recorded in the notes, before and after
