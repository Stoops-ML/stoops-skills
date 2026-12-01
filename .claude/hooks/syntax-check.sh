#!/usr/bin/env bash
# PreToolUse hook (project settings): before Claude runs a git commit in this
# repo, syntax-check the plugin's shell scripts. Exit 2 blocks the commit and
# hands the errors to Claude. Anything that isn't a commit passes untouched.
# The match is loose on purpose: a false positive (any input mentioning git
# and commit) only costs one quick check.

grep -qE 'git.*commit' || exit 0
cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0

errors=""
for file in hooks/*.sh tests/*.sh .claude/hooks/*.sh; do
  [ -f "$file" ] || continue
  errors+="$(bash -n "$file" 2>&1)"
done

[ -z "$errors" ] && exit 0
{
  echo "Shell syntax errors; fix them before committing:"
  echo "$errors"
} >&2
exit 2
