# 07: Encode the page data in one pass

**What to build:** `board.sh --html` builds its JSON by calling `json_str` for each string. Each call starts a `printf | sed | tr` pipeline, about six per ticket, and every process start is slow on Windows: the `html` section of `tests/ticket-board.test.sh` takes about 65 seconds. Collect each ticket's raw fields while the board loop runs, and encode them all at the end in a single `perl -MJSON::PP` call. Perl and `JSON::PP` ship with Git Bash and are already in the allowed runtime (`CODING_STANDARDS.md`). The board's text and the page's data stay exactly as they are.

Found in the retro after ticket 04.

**Blocked by:** 04 (`--html` writes the data page)

**Status:** resolved

- [x] `--html` starts one encoding process for the whole page, not one per string (manual: read the diff)
- [x] The embedded data is unchanged: the `html` section of `tests/ticket-board.test.sh` passes without edits to its expected JSON
- [x] A title the existing cases don't cover round-trips through the page: a backslash, a tab and a non-ASCII character (`é`, an em dash), compared as canonical JSON (a new case in `tests/ticket-board.test.sh`)
- [x] `<`, `>` and `&` are still written as `<`, `>` and `&`, so a title can't close the `<script>` element (the existing `</script>` title case, plus a grep that the page holds no raw `</script>` inside the data)
- [x] The `html` section's run time is recorded in the notes, before and after

## Notes

- `board.sh` collects each feature and ticket raw, one field per line, with a builtin `printf -v` (no process per field), and `encode_page` turns them into the page's JSON in one `perl -MJSON::PP` call. The JSON keeps the old key order and layout.
- Byte-for-byte check, by hand: a sample repo with `"`, `&`, `</script>`, `>`, a backslash, a tab, `é`, an em dash and a `\x01` control character in titles, plus blockers and a Spec-only feature, gave the same data line from the old and new `board.sh --html --all` (`cmp`).
- The test helper `canonical` now decodes and encodes UTF-8 (`JSON::PP->new->utf8`), so a non-ASCII title compares without a "Wide character" warning. No expected JSON changed.
- New cases: `html: a backslash, a tab and non-ASCII round-trip` and `html: the data holds no raw <, > or &` (which first checks the data holds the title). Both passed on the old code too, as expected for a refactor with byte-identical output.
- Run time of the `html` section: 82 s before (11 cases), 77 s after (13 cases). One run on a five-ticket repo: `--html` took about 15.5 to 18 s before and 11.5 s after, against about 11 s for the text board alone. Encoding used to cost 4 to 6 s per run and now costs about 0.3 s. Most of the section's time is now the text pass (`status_of`, `open_blockers_of` and `frontier_of` start `sed` per ticket), which this ticket leaves alone.
- Full suite (`bash tests/all.sh`): every suite passed; `drift-check.test.sh` 168 passed, `ticket-board.test.sh` 66 cases in 324 s.
- Review (`/code-review 902846e`, Standards and Spec sub-agents): no hard violations, nothing missing. In the follow-up commit, `record` drops newlines from a field, as the old `tr -d '\000-\037'` did, so a feature directory name holding one can't shift the fields after it. No test covers this, since NTFS can't name such a directory. Also in that commit: the perl helper `str` is now `json_or_null`, and the test's data extraction is one helper, `raw_page_data`. Left as is: the `</script>` alternative in the no-raw grep, which `[<>&]` already covers. It stays because it names the criterion.
