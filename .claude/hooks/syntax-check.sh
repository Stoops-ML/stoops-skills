#!/usr/bin/env bash
# PreToolUse hook (project settings): before Claude runs a git commit in this
# repo, syntax-check the plugin's shell scripts and run the drift check's smoke
# tests. Exit 2 blocks the commit and hands the errors to Claude. Anything that isn't a commit passes untouched.
# The match is loose on purpose: a false positive (any input mentioning git
# and commit) only costs one quick check.

grep -qE 'git.*commit' || exit 0
cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0

# Every shell script git can see: tracked, plus untracked but not ignored (a
# `git add -A && git commit` adds new files after this hook has run).
if ! scripts="$(git ls-files -z --cached --others --exclude-standard -- '*.sh' | tr '\0' '\n')"; then
  echo "Couldn't list the shell scripts with git ls-files; fix that before committing." >&2
  exit 2
fi
errors=""
while IFS= read -r file; do
  [ -f "$file" ] || continue
  errors+="$(bash -n "$file" 2>&1)"
done <<< "$scripts"

if [ -n "$errors" ]; then
  {
    echo "Shell syntax errors; fix them before committing:"
    echo "$errors"
  } >&2
  exit 2
fi

# The templates conform installs, and the skill's links to them.
if [ -f tests/templates.test.sh ] && ! templates="$(bash tests/templates.test.sh 2>&1)"; then
  {
    echo "Template checks failed; fix them before committing:"
    echo "$templates"
  } >&2
  exit 2
fi

# bash -n can't see the Perl inside the drift hook's heredocs, so also run the
# smoke cases: one per outcome, a few seconds.
[ -f tests/drift-check.test.sh ] || exit 0
if ! smoke="$(bash tests/drift-check.test.sh smoke: 2>&1)"; then
  {
    echo "Drift check smoke tests failed; fix them before committing:"
    echo "$smoke"
  } >&2
  exit 2
fi
exit 0
