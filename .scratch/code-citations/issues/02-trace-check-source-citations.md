# 02: Trace check reports stale Citations in source files

**What to build:** Extend `lib/trace-check.sh` with direction 4 (source → requirement), as in the spec's Check decision. Every `req-xxx-nnn` in a source file must name a live requirement: `undefined` (area code not in the README's Areas table, or the number not in that area's file) or `retired`, printed as `<source-file>: <req-id>: <reason>` like direction 3. Source files are tracked files that are not test files (direction 3's set), not under `docs/`, and not matched by `.drift-ignore`. Legacy IDs are not checked, and an `implemented` requirement nobody cites is not a finding. ID matching is direction 3's (`req-[a-z]{3}-[0-9]+` not preceded by a letter or digit and not followed by a digit). Update the script's header comment to list direction 4, and the trace-check mentions in the README and the requirements README template if they say "cited in a test".

**Blocked by:** 01

**Status:** ready-for-agent

- [x] Requirements first: no change — this repo has no `docs/requirements/` area files
- [x] A source file citing an ID whose area code isn't in the Areas table, or whose number isn't in the area file, is `undefined`; one citing a retired requirement is `retired` (`tests/trace-check.test.sh`)
- [x] A source file citing a live requirement gives no finding; an `implemented` requirement with no Citation gives none (same)
- [x] Not read: an untracked file, anything under `docs/` (and `.scratch/`, see the notes), a file `.drift-ignore` lists, a test file (direction 3 covers it, so no duplicate line); Legacy IDs are not checked (same)
- [x] An input the new direction doesn't obviously cover: a tracked binary file containing `req-aut-999`, and a source file with a Citation in a CRLF file, give the right result (same)
- [x] A clean repo still exits 0 with no output; findings from directions 3 and 4 each name their own file (same)
- [x] `bash tests/trace-check.test.sh` and `bash tests/syntax-check.test.sh` pass; existing cases pass unedited
- [x] `bash tests/drift-check.test.sh` passes (the hook runs the trace check, so a new direction can change its results); give the pass count in the notes

## Notes

- The drift check hook runs the trace check only on a commit that stages an area file, the README or a test file. A commit staging only source files, such as one that leaves a stale Citation after a retirement made earlier, isn't trace-checked by the hook; the script reports it when run directly, from `/conform`'s Check and from `/whats-next`. Widening the hook's trigger is out of scope here.

## Trial notes

- `bash tests/trace-check.test.sh` (new `d4` and `d4crlf` cases; the binary file is `src/blob.bin` with a NUL byte and `req-aut-999`), `bash tests/syntax-check.test.sh` and `bash tests/templates.test.sh` pass; existing trace-check cases pass unedited.
- `bash tests/drift-check.test.sh`: 196 passed, 0 failed, 0 skipped.
- A binary file (a NUL byte anywhere in it) isn't read: it isn't source code and has no comments to cite from.
- `.drift-ignore` is read from the working tree, like the area files, not from `HEAD` as the hook does.
- Deviation from the ticket text: `.scratch/` is not read either, like `docs/`. The existing `d3` case tracks a ticket under `.scratch/` that must not be read, and ticket text naming a retired ID would otherwise be a finding. The drift check exempts `.scratch/**` by default for the same reason.
- `templates/requirements-readme.md` line about the trace check now says "in a test or in source code (a Citation)"; `tests/templates.test.sh` quotes that sentence, so it changed with it. The README gained a sentence on the new direction and on the hook not checking source-only commits.
