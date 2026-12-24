# 04: The page is rewritten when tickets change

**What to build:** Once a repo has a page, it follows the tickets with no command. Claude or a subagent adds, changes, renames or deletes a ticket, Spec or map, and a background hook rewrites the page. The same check runs when the user sends a prompt and when Claude finishes, which picks up the user's own edits and `git pull`. A repo without a page is left alone. See the spec's "The hook".

Overlapping runs are ticket 05 and the failure notice is ticket 06. Here a run may rewrite while another does, which ticket 02's one-step replacement makes safe.

**Blocked by:** 01 (whether the hook can be `async`), 02 (the version and the one-step replacement)

**Status:** resolved

- [x] Requirements first: no change, since this repo has no Requirements files
- [x] A new suite feeds the hook an event's JSON on stdin in a scratch repo and reads the page's data, with a `# Covers:` header; the cases below are in it unless they say otherwise
- [x] A ticket added, changed, renamed and deleted, a Spec changed, a map changed and a new Feature each reach the page
- [x] It works for each kind of event the spec names, and for a file changed by a shell command
- [x] It works from the repo root, a subdirectory, and a worktree (whose own page is rewritten, not the main checkout's), and with a space in the repo's path
- [x] With nothing changed, the page isn't rewritten; a change to a file outside `.scratch/`, or in the page's own output directory, doesn't count
- [x] A change made after a write began reading and before it finished is picked up by the next check
- [x] With no page, nothing is written, in a repo with changed tickets; after the page is deleted, it isn't written again
- [x] An input the board's tests don't cover: malformed or empty event JSON, and a working directory that no longer exists, print nothing and exit 0
- [x] It prints nothing on either stream and exits 0 in every case, never runs the opener (a stub on `PATH`), changes no ticket file and leaves the tree clean
- [x] The hook reaches the page only through the board script, and restates no ticket rule
- [x] The plugin's hooks file registers it, in the way ticket 01 settled, on the editing tools, both shells, prompts and the end of a turn
- [x] The drift check is unchanged, and `bash tests/drift-check.test.sh` passes
- [x] The process-count suite covers the hook at 25 and 50 tickets, with a fixed bound for each of nothing changed, a rewrite, and no page
- [x] The time of a check that finds nothing is in the comments, measured over several runs (about 0.12 s expected on the Windows laptop)
- [x] The workflow doc describes the new suite
- [x] `bash tests/all.sh --since <base>` passes

## Comments

- **How it works.** `hooks/board-refresh.sh` takes the `cwd` from the event, goes up to the nearest `.git`, and stops if there is no page there. The board script now sets the page's modification time to the moment it began reading, so the moment and the page are replaced together, by hand or by the hook. The hook asks `find` whether any directory or `*.md` file up to three levels under `.scratch/`, the page's own directory aside, changed after that.
- **It looks at ctime, not the modification time.** A copy that keeps its old modification time (PowerShell's `Copy-Item` does) would otherwise be missed. A test covers it.
- **More than the page is made from counts.** Any Markdown file or directory change in those three levels causes a rewrite, such as a notes file beside a Spec. Naming the exact files would restate the board's rules in the hook. The cost is a rewrite that changes nothing.
- **The time of a check.** Nine runs each on the Windows laptop, on a copy of this repo's 79 tickets: with nothing changed 189 to 238 ms, median 206 ms, against the 0.12 s expected. With no page 78 to 127 ms, median 95 ms, nearly all of it bash starting. A rewrite took 2.9 to 3.3 s. Claude waits for none of it.
- **Process starts** besides the hook's own bash, at 25 and 50 tickets: none with no page (bound 0), 1 with nothing changed (bound 1), 3 for a rewrite (bound 5).
- **`--html` with an unknown Feature name** can now leave an empty `.scratch/.status/` directory behind, since it is made before the tickets are read. Git doesn't show it, and with no page in it the hook does nothing.
- **A page deleted while a rewrite is going** comes back when that rewrite finishes. Deleting it again turns updates off.
- **The drift check's suite** now names the two hook files it covers instead of all of `hooks/`, so a change to the new hook alone doesn't run it.
- **Suites.** `bash tests/all.sh --since b4084c4` passed (6 suites, 342 s), and `bash tests/all.sh` passed, all 11, in 521 s, both over budget on a slow machine. `drift-check.test.sh`: 198 passed. `bash tests/page-check.sh live clean` passed; the rest of the browser check wasn't run, since the page and its data are unchanged.
- **After review.** The case for a change made during a write passed even when the board script noted the time after reading the tickets. It now changes a ticket right after that ticket is read, and fails on a copy with that fault. The cases where nothing should happen now also check that a page was there, that the hook looked, and that the opener stubs work. The spec's 0.12 s for a check is now 0.2 s.
- **Not tried in a real session.** The suite runs the registered commands as Claude Code would; the live trial is ticket 07.
