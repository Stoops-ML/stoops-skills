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

# Skill scripts and lib/ keep paths with spaces whole: a file list built by
# word-splitting `$(ls …)` or `$(find …)` in a for loop breaks them.
splits=""
while IFS= read -r file; do
  case "$file" in skills/*/*.sh|lib/*.sh) ;; *) continue ;; esac
  [ -f "$file" ] || continue
  hits="$(grep -nE 'for[[:space:]]+[A-Za-z_][A-Za-z0-9_]*[[:space:]]+in[[:space:]]+\$\((ls|find)[[:space:]]' "$file")" \
    && splits+="$(printf '%s\n' "$hits" | sed "s|^|$file:|")"$'\n'
done <<< "$scripts"
if [ -n "$splits" ]; then
  {
    echo "A for loop word-splits a file list, which breaks paths with spaces. Loop over a glob (for f in dir/*.md), or read a find with while IFS= read -r f; do …; done < <(find …):"
    printf '%s' "$splits"
  } >&2
  exit 2
fi

# bash -n doesn't check the drift hook's Perl programs (lib/*.pl), so also run the
# smoke cases: one per outcome. They take over a minute on Windows, so they run
# only when the runner's selection for the uncommitted changes includes their
# suite (its `# Covers:` header). That selection counts untracked files, which a
# `git add -A && git commit` adds after this hook has run. When the runner can't
# say, they run.
run_smoke=0
if [ -f tests/drift-check.test.sh ]; then
  run_smoke=1
  if selected="$(bash tests/all.sh --since HEAD --list 2>/dev/null)"; then
    case $'\n'"$selected"$'\n' in *$'\ndrift-check\n'*) ;; *) run_smoke=0 ;; esac
  fi
fi

# The templates conform installs, and the skill's links to them: on every
# commit, beside the smoke cases.
out="$(mktemp -d)" || exit 2
trap 'rm -rf "$out"' EXIT
templates_pid="" smoke_pid="" failed=0
if [ -f tests/templates.test.sh ]; then
  bash tests/templates.test.sh > "$out/templates" 2>&1 & templates_pid=$!
fi
if [ "$run_smoke" = 1 ]; then
  bash tests/drift-check.test.sh smoke: > "$out/smoke" 2>&1 & smoke_pid=$!
fi
# report <pid> <file> <heading>: waits for a check, and prints it if it failed.
report() {
  [ -n "$1" ] || return 0
  wait "$1" && return 0
  { echo "$3 failed; fix them before committing:"; cat "$out/$2"; } >&2
  failed=2
}
report "$templates_pid" templates "Template checks"
report "$smoke_pid" smoke "Drift check smoke tests"
exit "$failed"
