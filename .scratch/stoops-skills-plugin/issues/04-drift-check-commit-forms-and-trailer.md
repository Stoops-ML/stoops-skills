# 04: Drift check: commit forms and trailer strictness

**What to build:** The drift check can't be bypassed by accident and reads the right message and diff for every commit form Claude uses. Commits the hook can't fully see are denied with the fix in the message. `-F`, `-C`, `--no-edit` and `--amend` work correctly. The trailer only counts when it is real: it must sit in the final trailer block and give a reason of at least three words.

Spec: `.scratch/spec-driven-workflow/spec.md` (Drift check hook § Trailer, unseeable commits, handled forms, deny messages 2–4; user stories 44, 45, 51, 52).

**Blocked by:** 02 (Drift check: core rule end to end)

**Status:** ready-for-agent

- [ ] `git add … && git commit …` in one command, `git commit -a`, and `git commit <paths>` are denied with deny message 2
- [ ] A commit with none of `-m`, `-F`, `-C` or `--no-edit` that isn't an amend is denied with deny message 3
- [ ] `-F <file>` reads the message from that file
- [ ] `-C <commit>` reads that commit's message
- [ ] `--amend` checks `HEAD~1`..index, using the new message if given, otherwise HEAD's message
- [ ] The trailer is recognised only in the message's final trailer block. A mention earlier in the body does not count
- [ ] An em dash, `-` and `--` are all accepted after `unchanged`
- [ ] A trailer whose reason is under three words, or that isn't in the final trailer block, is denied with deny message 4
- [ ] Commands are parsed correctly whether they come through the `Bash` or the `PowerShell` tool, including multiple `-m` flags and quoted messages
- [ ] Harness tests cover every form above, with both tool names
