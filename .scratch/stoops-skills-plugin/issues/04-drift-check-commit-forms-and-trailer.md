# 04: Drift check: commit forms and trailer strictness

**What to build:** The drift check can't be bypassed by accident and reads the right message and diff for every commit form Claude uses. Commits the hook can't fully see are denied with the fix in the message. `-F`, `-C`, `--no-edit` and `--amend` work correctly. The trailer only counts when it is real: it must sit in the final trailer block and give a reason of at least three words.

Spec: `.scratch/spec-driven-workflow/spec.md` (Drift check hook § Trailer, unseeable commits, handled forms, deny messages 2–4; user stories 44, 45, 51, 52).

**Blocked by:** 02 (Drift check: core rule end to end)

**Status:** resolved

- [x] `git add … && git commit …` in one command, `git commit -a`, and `git commit <paths>` are denied with deny message 2
- [x] A commit with none of `-m`, `-F`, `-C` or `--no-edit` that isn't an amend is denied with deny message 3
- [x] `-F <file>` reads the message from that file
- [x] `-C <commit>` reads that commit's message
- [x] `--amend` checks `HEAD~1`..index, using the new message if given, otherwise HEAD's message
- [x] The trailer is recognised only in the message's final trailer block. A mention earlier in the body does not count
- [x] An em dash, `-` and `--` are all accepted after `unchanged`
- [x] A trailer whose reason is under three words, or that isn't in the final trailer block, is denied with deny message 4
- [x] Commands are parsed correctly whether they come through the `Bash` or the `PowerShell` tool, including multiple `-m` flags and quoted messages
- [x] Harness tests cover every form above, with both tool names

**Notes from implementation:**

- "Final trailer block" is the last paragraph, when it isn't the subject paragraph and every line is `Token: value` or a folded continuation. The trailer can sit anywhere in that block, so `Co-Authored-By:` lines after it are fine. Only a line starting `Requirements: unchanged` counts as an attempt (deny message 4). Other prose that starts with `Requirements:` gets deny message 1.
- The multi-line forms the tools use are read: Bash `-m "$(cat <<'EOF' … EOF)"` and PowerShell here-strings `@'…'@` / `@"…"@`. Without this, nearly every real Claude commit would be misread.
- A message value that the shell would expand (`$var`, `$(…)`, backticks, an unquoted heredoc with `$`) can't be read, so it gets deny message 3. Otherwise `$a $b $c` could pass the three-word rule.
- Message 2 is broader than the spec's list, failing closed. It covers:
  - any git command other than a read-only one (`status`, `diff`, `log`, …) earlier in the same tool call, not just `git add`
  - a second `git commit` later in the call
  - `-i`/`-o`/`-p`/`--interactive` and `--pathspec-from-file`
  - a redirected index or repo (`GIT_INDEX_FILE=`, `--git-dir`)
  - any unknown option, including git's abbreviations such as `--amen`
- Commits wrapped in shell blocks are found: `if …; then git commit …; fi`, `{ …; }`, `( … )`, and PowerShell's `if ($?) { git commit … }`.
- `--trailer` values are added the way git does: into the final trailer block, or as a new one.
- `-C` with a value that starts with `-` fails the hook, so it can't be passed to `git log` as an option.
- Not covered: `-c`/`--reedit-message`, `--fixup` and `--squash` without `-m` get deny message 3, which is what the spec's list implies. `--no-edit` alone doesn't read `MERGE_MSG`, so the message is treated as empty.
