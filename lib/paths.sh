#!/usr/bin/env bash
# The path rules shared by the drift check (hooks/drift-check.sh) and the trace
# check (lib/trace-check.sh): what an area file is, what a test file is, and
# how paths are matched against gitignore-style patterns. Sourced, never run.
# Runtime: bash, git and coreutils.

# What component_of hands back.
PATHS_owner=""

# Whether the repo path $1 is a Requirements area file: docs/requirements/*.md,
# not in a subdirectory, other than README.md.
is_area_file() {
  case "$1" in
    docs/requirements/README.md | docs/requirements/*/*) return 1 ;;
    docs/requirements/*.md) return 0 ;;
    *) return 1 ;;
  esac
}

# Components. The repo root is the folder "", and a Component its path from the
# root with a trailing "/" (lib/components.pl finds them). conformed_dirs holds
# the conformed Components' folders as keys, set by the caller.
declare -A conformed_dirs=()

# Whether $1 is a Requirements area file, the root's or a Component's.
is_any_area_file() {
  local dir=""
  if [[ "$1" == */docs/requirements/* ]]; then
    dir="${1%docs/requirements/*}"
    [ -n "${conformed_dirs["$dir"]+set}" ] || dir=""
  fi
  is_area_file "${1#"$dir"}"
}

# Sets PATHS_owner to the folder the path $1 belongs to: the nearest Component
# above it among the keys of the associative array named $2, or "", the root.
component_of() {
  local -n dirs="$2"
  PATHS_owner="$1"
  while [[ "$PATHS_owner" == */* ]]; do
    PATHS_owner="${PATHS_owner%/*}"
    [ -z "${dirs["$PATHS_owner/"]+set}" ] || { PATHS_owner+=/; return 0; }
  done
  PATHS_owner=""
}

# Whether the repo path $1 is in a folder of records, which holds no source: a
# .scratch/ at any depth, or the docs/ of the conformed Component the path
# belongs to among the keys of the associative array named $2. The root's docs/
# isn't a Component's.
in_record_folder() {
  [[ "/$1" != */.scratch/* ]] || return 0
  component_of "$1" "$2"
  [ -n "$PATHS_owner" ] && [[ "$1" == "$PATHS_owner"docs/* ]]
}

# split_paths <matcher> <folders> <path>...: writes each path, relative to the
# folder it belongs to among the keys of the associative array named <folders>,
# to <matcher>/paths-<number>, that folder's list for matching_by_component. The
# caller sets component_number, keyed "/<folder>", the root's "/" being 0; the
# lists of all its folders are written afresh.
split_paths() {
  local matcher="$1" folders="$2" path n fd fds=()
  local -n folder_set="$2"
  shift 2
  for n in "${component_number[@]}"; do : > "$matcher/paths-$n" || return 1; done
  # With no Component, every path is the root's: the whole list in one write.
  if [ "${#folder_set[@]}" -eq 0 ]; then
    [ $# -eq 0 ] || printf '%s\0' "$@" > "$matcher/paths-0" || return 1
    return 0
  fi
  for n in "${component_number[@]}"; do
    exec {fd}> "$matcher/paths-$n" || return 1
    fds[n]=$fd
  done
  for path in "$@"; do
    component_of "$path" "$folders"
    printf '%s\0' "${path#"$PATHS_owner"}" >&"${fds[${component_number["/$PATHS_owner"]}]}"
  done
  for fd in "${fds[@]}"; do exec {fd}>&-; done
}

# Matches patterns relative to a Component against paths relative to it, for
# many Components with no more git starts than one needs. The caller sets
# job_dir and job_patterns, one entry for each set of patterns and the folder it
# belongs to; component_number, keyed "/<folder>", which numbers the folders;
# $1/paths-<number>, the folder's paths, NUL-terminated; and an empty matcher
# repo at $1 (new_matcher) that also has a directory <number> for each folder.
# Writes $1/match-<job> for each job: the paths its patterns match. One git
# start matches one set of each folder, so it takes as many starts as the folder
# with the most sets has. Call it in the caller's shell, not a subshell.
matching_by_component() {
  local matcher="$1" i n round=0 path pending listed
  local -A sets=() job_of=()
  local job_round=()
  for i in "${!job_dir[@]}"; do
    job_round[i]="${sets["/${job_dir[i]}"]:-0}"
    sets["/${job_dir[i]}"]=$((job_round[i] + 1))
    : > "$matcher/match-$i"
  done
  while :; do
    job_of=() pending=0
    for i in "${!job_dir[@]}"; do
      [ "${job_round[i]}" -eq "$round" ] || continue
      n="${component_number["/${job_dir[i]}"]}"
      [ -s "$matcher/paths-$n" ] || continue
      job_of[$n]=$i pending=1
      printf '%s\n' "${job_patterns[i]}" > "$matcher/$n/.gitignore" || return 1
    done
    if [ "$pending" -eq 1 ]; then
      for n in "${!job_of[@]}"; do
        mapfile -d '' -t listed < "$matcher/paths-$n"
        printf '%s\0' "${listed[@]/#/$n/}"
      done | matching_paths "$matcher" "" > "$matcher/matched" || return 1
      while IFS= read -r -d '' path; do
        printf '%s\0' "${path#*/}" >> "$matcher/match-${job_of[${path%%/*}]}"
      done < "$matcher/matched"
    fi
    round=$((round + 1))
    pending=0
    for i in "${!job_dir[@]}"; do
      [ "${job_round[i]}" -lt "$round" ] || { pending=1; break; }
    done
    [ "$pending" -eq 1 ] || break
  done
}

# Prints, NUL-terminated, the paths given NUL-terminated on stdin that a drift
# ignore file exempts; a path may be printed twice. $1 is a directory holding
# "ignores", NUL-terminated pairs of a folder and the patterns of its drift
# ignore file, the root's ("") and every conformed Component's, and an empty
# matcher repo "match" (new_matcher). The root's patterns apply to every path; a
# Component's are relative to it and apply to the paths that belong to it.
ignored_paths() (
  local matcher="$1/match" root_patterns="" dir patterns path i
  local -A conformed_dirs=() component_number=([/]=0)
  local job_dir=() job_patterns=() paths=()
  { IFS= read -r -d '' dir && IFS= read -r -d '' root_patterns
    while IFS= read -r -d '' dir && IFS= read -r -d '' patterns; do
      conformed_dirs["$dir"]=1
      component_number["/$dir"]="${#component_number[@]}"
      [ -n "$patterns" ] || continue
      job_dir+=("$dir")
      job_patterns+=("$patterns")
    done
  } < "$1/ignores"
  mapfile -d '' -t paths
  [ "${#paths[@]}" -gt 0 ] || exit 0
  printf '%s\0' "${paths[@]}" | matching_paths "$matcher" "$root_patterns" || exit 2
  [ "${#job_dir[@]}" -gt 0 ] || exit 0
  mkdir -p "${component_number[@]/#/$matcher/}" || exit 2   # one start for them all
  split_paths "$matcher" conformed_dirs "${paths[@]}" || exit 2
  matching_by_component "$matcher" || exit 2
  for i in "${!job_dir[@]}"; do
    while IFS= read -r -d '' path; do
      printf '%s\0' "${job_dir[i]}$path"
    done < "$matcher/match-$i"
  done
)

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
