#!/usr/bin/env bash
# Runs every tests/*.test.sh and prints the suites it runs, a progress line as
# each suite ends, then one summary line per suite in alphabetical order: its
# result, how long it took and its own last line. A failing suite's FAIL lines
# follow the summary. Exits non-zero when any suite fails.
#   bash tests/all.sh            # every suite side by side (the default)
#   bash tests/all.sh --serial   # one suite at a time, to measure each one's own time
# Each suite's output goes to its own file, so suites never interleave. A run
# over its budget prints a warning after the summary but keeps its exit code.
# ALL_BUDGET_FULL and ALL_BUDGET_SELECTIVE override the budgets, for tests.

set -u
BUDGET_FULL="${ALL_BUDGET_FULL:-300}"                # seconds, for a full run
BUDGET_SELECTIVE="${ALL_BUDGET_SELECTIVE:-120}"      # seconds, for a selective run (--since)

serial=0
for arg in "$@"; do
  case "$arg" in
    --serial) serial=1 ;;
    *) echo "usage: bash tests/all.sh [--serial]" >&2; exit 2 ;;
  esac
done

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'jobs="$(jobs -p)"; [ -z "$jobs" ] || kill $jobs 2>/dev/null; rm -rf "$tmp"' EXIT
# list_suites: sets suites to every tests/*.test.sh in byte order, so the
# summary order is fixed, without passing LC_ALL=C on to the suites.
list_suites() { local LC_ALL=C; suites=("$ROOT"/tests/*.test.sh); }
list_suites
budget="$BUDGET_FULL"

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

printf 'Running %d suites%s:' "${#suites[@]}" "$([ "$serial" = 1 ] && echo ', one at a time')"
for suite in "${suites[@]}"; do printf ' %s' "$(basename "$suite" .test.sh)"; done; echo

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
