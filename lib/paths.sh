#!/usr/bin/env bash
# The path rules shared by the drift check (hooks/drift-check.sh) and the trace
# check (lib/trace-check.sh): what an area file is, what a test file is, and
# how paths are matched against gitignore-style patterns. Sourced, never run.
# Runtime: bash, git and coreutils.

# Whether the repo path $1 is a Requirements area file: docs/requirements/*.md,
# not in a subdirectory, other than README.md.
is_area_file() {
  case "$1" in
    docs/requirements/README.md | docs/requirements/*/*) return 1 ;;
    docs/requirements/*.md) return 0 ;;
    *) return 1 ;;
  esac
}

# Prints the test-file patterns in lib/test-patterns.gitignore, CR dropped (a
# CRLF checkout must match the same files). Fails when the file is missing,
# unreadable or empty.
read_test_patterns() {
  local patterns
  local dir="${BASH_SOURCE[0]%/*}"
  [ "$dir" != "${BASH_SOURCE[0]}" ] || dir=.
  { patterns="$(< "$dir/test-patterns.gitignore")"; } 2>/dev/null &&
    [ -n "$patterns" ] || return 1
  printf '%s\n' "${patterns//$'\r'/}"
}

# Clears every GIT_* variable from the environment, so git in a scratch repo
# sees that repo alone: GIT_DIR, GIT_INDEX_FILE and the like would point it at
# the checked repo instead. Call it in a subshell.
clear_git_env() {
  local name
  while IFS= read -r name; do
    case "$name" in GIT_*) unset "$name" ;; esac
  done < <(compgen -e)
}

# Makes the empty repo at $1 that matching_paths matches in, so that the
# checked repo's .gitignore files and exclude settings play no part.
# Made by hand, not by git init: one program start, and less work.
new_matcher() {
  mkdir -p "$1/.git/info" "$1/.git/objects" "$1/.git/refs" &&
    printf 'ref: refs/heads/main\n' > "$1/.git/HEAD"
}

# Prints, NUL-terminated, the paths given NUL-terminated on stdin that match
# the gitignore patterns in $2, by git's own matcher in the repo at $1.
# Matching is case-sensitive on every OS.
matching_paths() (
  local status=0
  clear_git_env
  printf '%s\n' "$2" > "$1/.git/info/exclude" || exit 2
  git -C "$1" -c core.excludesFile= -c core.ignoreCase=false \
    check-ignore --no-index --stdin -z || status=$?
  [ "$status" -le 1 ]   # 1 just means nothing matched
)
