#!/usr/bin/env bash
# Tests the test runner (tests/all.sh) at its command line. Each case copies the
# runner into a throwaway repo's tests/ next to stub suites; the runner finds
# suites relative to itself, so it runs the stubs, never the real suites. Each
# stub records that it ran and what else was running, then sleeps and exits
# as the case sets.
#   bash tests/runner.test.sh

set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUNNER="$ROOT/tests/all.sh"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
export GIT_CEILING_DIRECTORIES="$tmp"   # a case's repo never finds one above it
unset ALL_BUDGET_FULL ALL_BUDGET_SELECTIVE   # the cases set the budgets they need
failed=0

# new_repo <name>: a repo with the runner in tests/ and no suites yet.
new_repo() {
  r="$tmp/$1"; mkdir -p "$r/tests" "$r/ran" "$r/running" "$r/seen" "$r/met"; cd "$r" || exit 1
  git init -q -b main; git config core.autocrlf false
  cp "$RUNNER" tests/all.sh
}
# stub <name> <seconds> <exit-code> [<line>...]: a suite tests/<name>.test.sh
# that touches ran/<name>, writes to seen/<name> how many other stubs were
# running when it started, sleeps, prints each <line>, then exits. With a file
# `barrier` holding a count, it first waits (up to 20s) until that many stubs
# have started, and touches met/<name> if they did. Wall-clock times are too
# noisy beside the other suites, so side by side is checked by overlap instead.
stub() {
  local name="$1" secs="$2" code="$3"; shift 3
  { printf '#!/usr/bin/env bash\nr=%q name=%q\n' "$r" "$name"
    cat <<'STUB'
shopt -s nullglob
touch "$r/ran/$name" "$r/running/$name"
running=("$r"/running/*); echo "$((${#running[@]} - 1))" > "$r/seen/$name"
if [ -f "$r/barrier" ]; then
  want="$(cat "$r/barrier")"
  for _ in $(seq 200); do started=("$r"/ran/*); [ "${#started[@]}" -ge "$want" ] && break; sleep 0.1; done
  [ "${#started[@]}" -ge "$want" ] && touch "$r/met/$name"
fi
STUB
    printf 'sleep %s\nrm "$r/running/$name"\n' "$secs"
    for line in "$@"; do printf 'echo %q\n' "$line"; done
    printf 'exit %s\n' "$code"
  } > "tests/$name.test.sh"
}
# run [<arg>...]: runs the copied runner; sets $out and $code.
run() { out="$(bash tests/all.sh "$@" 2>&1)"; code=$?; }
# check <name> <command...>: passes when the command succeeds.
check() {
  local name="$1"; shift
  if "$@"; then echo "ok   - $name"; else echo "FAIL - $name"; printf '%s\n' "$out" | sed 's/^/       | /'; failed=1; fi
}

all_ran() { local s; for s in "$@"; do [ -f "ran/$s" ] || return 1; done; }
all_met() { local s; for s in "$@"; do [ -f "met/$s" ] || return 1; done; }
# all_alone <stub>...: each stub saw no other stub running when it started.
all_alone() { local s; for s in "$@"; do [ "$(cat "seen/$s")" = 0 ] || return 1; done; }
# any_saw_others <stub>...: some stub saw another running when it started.
any_saw_others() { local s; for s in "$@"; do [ "$(cat "seen/$s")" -gt 0 ] && return 0; done; return 1; }
# first_line <text>: is the first line of the output.
first_line() { [ "$(printf '%s\n' "$out" | head -1)" = "$1" ]; }
# summary: the summary lines, from "Summary:" up to the Total line.
summary() { printf '%s\n' "$out" | sed -n '/^Summary:$/,/^Total /p' | sed '1d;$d'; }
# order: the suite names in the summary, in the order printed.
order() { summary | awk '{print $2}' | tr '\n' ' '; }

# --- Parallel and serial ---
# Side by side, each stub waits until all three have started, which a serial
# run never allows. One at a time, no stub sees another running, though each
# sleeps 1s. Created out of alphabetical order, and in the parallel case a
# finishes last and c first, so the summary's order can't come from creation
# or finishing order.

new_repo par; echo 3 > barrier
stub c 0 0 "c passed"; stub a 2 0 "a passed"; stub b 1 0 "b passed"
run
check "parallel: exit 0 when every suite passes" [ "$code" = 0 ]
check "parallel: every suite ran" all_ran a b c
check "parallel: the suites run side by side" all_met a b c
check "parallel: a stub sees the others running (so the serial check can fail)" any_saw_others a b c
check "parallel: the summary lists suites in alphabetical order" [ "$(order)" = "a.test.sh b.test.sh c.test.sh " ]
check "parallel: each summary line has its result, time and last line" \
  bash -c '[[ "$1" =~ ^pass\ +a\.test\.sh\ +[0-9]+s\ +a\ passed$ ]]' _ "$(summary | head -1)"
check "parallel: lists the suites it runs before any ends" first_line "Running 3 suites: a b c"
check "parallel: a progress line per suite before the summary" \
  [ "$(printf '%s\n' "$out" | sed '/^Summary:$/q' | grep -c '^pass ')" = 3 ]

new_repo ser
stub c 1 0 "c passed"; stub a 1 0 "a passed"; stub b 1 0 "b passed"
run --serial
check "serial: exit 0 when every suite passes" [ "$code" = 0 ]
check "serial: every suite ran" all_ran a b c
check "serial: the suites run one at a time" all_alone a b c
check "serial: the summary lists suites in alphabetical order" [ "$(order)" = "a.test.sh b.test.sh c.test.sh " ]
check "serial: says it runs one at a time" first_line "Running 3 suites, one at a time: a b c"

new_repo bad; stub a 0 0 "all passed"
run --fast
check "an unknown argument exits 2" [ "$code" = 2 ]
check "an unknown argument runs no suite" [ ! -f ran/a ]
run
check "without the unknown argument, the same suite runs" all_ran a

# --- A failing suite ---

new_repo fail
stub a 0 0 "all passed"
stub b 0 1 "ok   - one" "FAIL - two: wrong" "ok   - three" "FAIL - four: worse" "1 failed"
stub c 0 0 "all passed"
for mode in parallel serial; do
  if [ "$mode" = serial ]; then run --serial; else run; fi
  check "$mode: exit non-zero when a suite fails" [ "$code" != 0 ]
  check "$mode: the failing suite's summary line says FAIL" \
    bash -c '[[ "$1" =~ ^FAIL\ +b\.test\.sh\ +[0-9]+s\ +1\ failed$ ]]' _ "$(summary | sed -n 2p)"
  check "$mode: the FAIL lines follow the summary, under the suite's name" \
    [ "$(printf '%s\n' "$out" | sed '1,/^Total /d' | grep -v '^$')" = "$(printf '== b.test.sh\nFAIL - two: wrong\nFAIL - four: worse')" ]
done

# --- Budgets ---

new_repo budget; stub a 2 0 "all passed"
ALL_BUDGET_FULL=1 run
check "over budget: a warning line after the summary" \
  bash -c 'printf "%s\n" "$1" | sed "1,/^Total /d" | grep -q "^WARNING: the run took [0-9]*s, over its 1s budget$"' _ "$out"
check "over budget: the exit code stays 0" [ "$code" = 0 ]
stub b 0 1 "FAIL - x" "1 failed"
ALL_BUDGET_FULL=1 run
check "over budget with a failing suite: the exit code stays non-zero" [ "$code" != 0 ]
run
check "within budget: no warning" \
  bash -c 'printf "%s\n" "$1" | grep -q "^Total " && ! printf "%s\n" "$1" | grep -q WARNING' _ "$out"

[ "$failed" = 0 ] && echo "all passed"
exit "$failed"
