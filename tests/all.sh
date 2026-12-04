#!/usr/bin/env bash
# Runs every tests/*.test.sh one after another (never in parallel, so the run
# times stay comparable) and prints one summary line per suite: its result, its
# own last line and how long it took. A failing suite's FAIL lines follow the
# summary. About nine minutes on Windows: run it with run_in_background.
#   bash tests/all.sh

set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
failed=0 summary="" failures=""

for suite in "$ROOT"/tests/*.test.sh; do
  name="$(basename "$suite")"
  start="$SECONDS"
  bash "$suite" > "$tmp/out" 2>&1; code=$?
  took=$((SECONDS - start))
  last="$(tr -d '\r' < "$tmp/out" | grep -v '^[[:space:]]*$' | tail -1)"
  if [ "$code" = 0 ]; then result="pass"; else result="FAIL"; failed=1
    failures="$failures"$'\n'"== $name"$'\n'"$(tr -d '\r' < "$tmp/out" | grep '^FAIL')"
  fi
  summary="$summary$(printf '%-4s %-26s %4ds  %s' "$result" "$name" "$took" "$last")"$'\n'
  printf '%-4s %-26s %4ds\n' "$result" "$name" "$took"   # progress, as each suite ends
done

echo; echo "Summary:"; printf '%s' "$summary"
[ -n "$failures" ] && printf '%s\n' "$failures"
exit "$failed"
