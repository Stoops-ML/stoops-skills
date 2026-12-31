#!/usr/bin/env bash
# Runs every tests/*.test.sh and prints the suites it runs, a progress line as
# each suite ends, then one summary line per suite in alphabetical order: its
# result, how long it took and its own last line. A failing suite's FAIL lines
# follow the summary. Exits non-zero when any suite fails.
#   bash tests/all.sh                 # every suite side by side (the default)
#   bash tests/all.sh --serial        # one suite at a time, to measure each one's own time
#   bash tests/all.sh --since <ref>   # only the suites that cover the files changed since <ref>
#   bash tests/all.sh --list          # print the names of the suites it would run, and run none
# Each suite's output goes to its own file, so suites never interleave. A run
# over its budget prints a warning after the summary but keeps its exit code.
# ALL_BUDGET_FULL and ALL_BUDGET_SELECTIVE override the budgets, for tests.
#
# --since compares <ref> with the working tree, plus untracked files that
# aren't ignored. Each suite declares what it covers in its leading comments:
#   # Covers: <pattern> ...   git pathspec globs relative to the repo root,
#                             space-separated (`*` also matches `/`; a
#                             directory covers everything under it)
#   # Covers: always ...      the suite runs on every selective run
# Each changed file, in turn: a file on IGNORE selects nothing; a change to
# this runner selects every suite; otherwise the file selects each suite whose
# header matches it, and a suite's own file selects that suite; a file that
# selects no suite selects every suite. Before a selective run, a pattern that
# matches no tracked file is an error. A full run doesn't read the headers.

set -u
BUDGET_FULL="${ALL_BUDGET_FULL:-300}"                # seconds, for a full run
BUDGET_SELECTIVE="${ALL_BUDGET_SELECTIVE:-120}"      # seconds, for a selective run (--since)
# Changed files that select no suite: tickets, specs, docs, the CI workflow, and
# the scripts run by hand (the page's browser check and the trial scripts).
IGNORE=(.scratch/ docs/ .github/ GLOSSARY.md CODING_STANDARDS.md CLAUDE.md .claude-plugin/plugin.json 'tests/page-check.*'
  tests/conform-trial-setup.sh tests/conform-trial-check.sh tests/conform-rerun-check.sh tests/conventions-trial-seed.sh)

usage() { echo "usage: bash tests/all.sh [--serial] [--since <ref>] [--list]" >&2; exit 2; }
serial=0 selective=0 since="" list=0
while [ $# -gt 0 ]; do
  case "$1" in
    --serial) serial=1 ;;
    --list) list=1 ;;
    --since) [ $# -ge 2 ] || usage; selective=1 since="$2"; shift ;;
    *) usage ;;
  esac
  shift
done

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'jobs="$(jobs -p)"; [ -z "$jobs" ] || kill $jobs 2>/dev/null; rm -rf "$tmp"' EXIT
# list_suites: sets suites to every tests/*.test.sh in byte order, so the
# summary order is fixed, without passing LC_ALL=C on to the suites.
list_suites() { local LC_ALL=C; suites=("$ROOT"/tests/*.test.sh); }
list_suites
budget="$BUDGET_FULL"

# matches <pattern> <path>: git's default pathspec rule. The path is the
# pattern, lies under it as a directory, or matches it as a glob in which `*`
# also matches `/`.
matches() {
  local p="${1%/}"
  [[ "$2" == "$p" || "$2" == "$p"/* || "$2" == $p ]]
}
# read_covers <suite>: sets covers to the patterns on the `# Covers:` lines of
# the suite's leading comment block.
read_covers() {
  local line
  covers=""
  while IFS= read -r line; do
    line="${line%$'\r'}"
    case "$line" in
      '# Covers:'*) covers+=" ${line#'# Covers:'}" ;;
      '#'*) ;;
      *) break ;;
    esac
  done < "$1"
}
# names <suite-path>...: prints each suite's name, without tests/ and .test.sh,
# after a space.
names() { local s; for s in "$@"; do s="${s##*/}"; printf ' %s' "${s%.test.sh}"; done; }

if [ "$selective" = 1 ]; then
  if ! git -C "$ROOT" rev-parse --verify --quiet "$since^{commit}" > /dev/null; then
    echo "tests/all.sh: --since: git can't resolve '$since' to a commit" >&2; exit 2
  fi
  # git's stderr (such as line-ending warnings) is shown only when it fails.
  if ! git -C "$ROOT" ls-files -z > "$tmp/tracked" 2> "$tmp/git.err" \
     || ! git -C "$ROOT" diff -z --name-only --no-renames "$since" -- > "$tmp/changed" 2>> "$tmp/git.err" \
     || ! git -C "$ROOT" ls-files -z --others --exclude-standard >> "$tmp/changed" 2>> "$tmp/git.err"; then
    cat "$tmp/git.err" >&2
    echo "tests/all.sh: --since: couldn't list the changed files with git" >&2; exit 2
  fi
  tracked=(); while IFS= read -r -d '' f; do tracked+=("$f"); done < "$tmp/tracked"
  changed=(); while IFS= read -r -d '' f; do changed+=("$f"); done < "$tmp/changed"

  # Each suite's patterns, and the stale-header check.
  pats_of=() always=() stale=()
  for i in "${!suites[@]}"; do
    read_covers "${suites[$i]}"; pats_of[i]="$covers"; always[i]=0
    read -ra pats <<< "$covers"
    for p in ${pats[@]+"${pats[@]}"}; do
      if [ "$p" = always ]; then always[i]=1; continue; fi
      hit=0; for f in "${tracked[@]}"; do matches "$p" "$f" && { hit=1; break; }; done
      [ "$hit" = 1 ] || stale+=("${suites[$i]#"$ROOT"/}: the # Covers: pattern '$p' matches no tracked file")
    done
  done
  if [ "${#stale[@]}" -gt 0 ]; then
    printf 'tests/all.sh: %s\n' "${stale[@]}" >&2
    echo "Fix the header (a renamed or deleted file?) before a selective run; no suite ran." >&2
    exit 2
  fi

  # Selection, one changed file at a time.
  picked=("${always[@]}") runner_changed=0 unmapped=()
  for f in ${changed[@]+"${changed[@]}"}; do
    ignored=0; for p in "${IGNORE[@]}"; do matches "$p" "$f" && { ignored=1; break; }; done
    [ "$ignored" = 1 ] && continue
    if [ "$f" = tests/all.sh ]; then runner_changed=1; continue; fi
    hit=0
    for i in "${!suites[@]}"; do
      if [ "$f" = "${suites[$i]#"$ROOT"/}" ]; then picked[i]=1 hit=1; continue; fi
      read -ra pats <<< "${pats_of[$i]}"
      for p in ${pats[@]+"${pats[@]}"}; do
        [ "$p" = always ] && continue
        matches "$p" "$f" && { picked[i]=1 hit=1; break; }
      done
    done
    [ "$hit" = 1 ] || unmapped+=("$f")
  done
  selected=() skipped=()
  for i in "${!suites[@]}"; do
    if [ "$runner_changed" = 1 ] || [ "${#unmapped[@]}" -gt 0 ] || [ "${picked[$i]}" = 1 ]; then
      selected+=("${suites[$i]}")
    else
      skipped+=("${suites[$i]}")
    fi
  done
  total_suites="${#suites[@]}"; suites=(${selected[@]+"${selected[@]}"})
  # A run that skips no suite is a full run, and is held to the full budget.
  [ "${#skipped[@]}" -gt 0 ] && budget="$BUDGET_SELECTIVE"
fi

if [ "$list" = 1 ]; then
  for suite in ${suites[@]+"${suites[@]}"}; do name="${suite##*/}"; echo "${name%.test.sh}"; done
  exit 0
fi

# run_suite <path>: runs one suite with its output in $tmp/<name>.out, writes
# its exit code and time to $tmp/<name>.code and .took, and prints a progress line.
run_suite() {
  local name start code took result
  name="$(basename "$1")"; start="$SECONDS"
  bash "$1" > "$tmp/$name.out" 2>&1; code=$?
  took=$((SECONDS - start))
  echo "$code" > "$tmp/$name.code"; echo "$took" > "$tmp/$name.took"
  if [ "$code" = 0 ]; then result="pass"; else result="FAIL"; fi
  printf '%-4s %-26s %4ds\n' "$result" "$name" "$took"
}

one_at_a_time="$([ "$serial" = 1 ] && echo ', one at a time')"
if [ "$selective" = 1 ]; then
  echo "Running ${#suites[@]} of $total_suites suites for changes since $since$one_at_a_time:$(names "${suites[@]}")"
  [ "$runner_changed" = 1 ] && echo "Every suite: the runner (tests/all.sh) changed"
  for f in ${unmapped[@]+"${unmapped[@]}"}; do echo "Every suite: no # Covers: header matches $f"; done
  [ "${#skipped[@]}" -gt 0 ] && echo "Skipped, as no changed file is in their # Covers: header:$(names "${skipped[@]}")"
else
  echo "Running ${#suites[@]} suites$one_at_a_time:$(names "${suites[@]}")"
fi

start="$SECONDS"
for suite in "${suites[@]}"; do
  if [ "$serial" = 1 ]; then run_suite "$suite"; else run_suite "$suite" & fi
done
wait
total=$((SECONDS - start))

failed=0 failures=""
echo; echo "Summary:"
for suite in "${suites[@]}"; do
  name="$(basename "$suite")"
  code="$(cat "$tmp/$name.code")"; took="$(cat "$tmp/$name.took")"
  last="$(tr -d '\r' < "$tmp/$name.out" | grep -v '^[[:space:]]*$' | tail -1)"
  if [ "$code" = 0 ]; then result="pass"; else result="FAIL"; failed=1
    failures="$failures"$'\n'"== $name"$'\n'"$(tr -d '\r' < "$tmp/$name.out" | grep '^FAIL')"
  fi
  printf '%-4s %-26s %4ds  %s\n' "$result" "$name" "$took" "$last"
done
printf 'Total %31ds\n' "$total"
[ "$total" -gt "$budget" ] && echo "WARNING: the run took ${total}s, over its ${budget}s budget"
[ -n "$failures" ] && printf '%s\n' "$failures"
exit "$failed"
