#!/usr/bin/env bash
# Covers: tests/all.sh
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
  printf '%s\n' ran/ running/ seen/ met/ barrier > .gitignore   # the stubs' records
  cp "$RUNNER" tests/all.sh
}
# stub <name> <seconds> <exit-code> [<line>...]: a suite tests/<name>.test.sh
# that touches ran/<name>, writes to seen/<name> how many other stubs were
# running when it started, sleeps, prints each <line>, then exits. With a file
# `barrier` holding a count, it first waits (up to 20s) until that many stubs
# have started, and touches met/<name> if they did. Wall-clock times are too
# noisy beside the other suites, so side by side is checked by overlap instead.
# With COVERS set, the stub's header has the line `# Covers: $COVERS`.
stub() {
  local name="$1" secs="$2" code="$3"; shift 3
  { printf '#!/usr/bin/env bash\n'
    [ -z "${COVERS-}" ] || printf '# Covers: %s\n' "$COVERS"
    printf 'r=%q name=%q\n' "$r" "$name"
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

# --- Selective run (--since) ---
# A repo with an always-run stub and three stubs covering a file, a glob and a
# directory, committed as $base. Each case resets to $base, changes files and
# runs the runner with --since $base.

commit() { git add -A && git -c user.name=t -c user.email=t@t commit -q -m "$1"; }
reset() { git reset -q --hard "$base"; git clean -qfd; rm -f ran/*; }
# ran_only <stub>...: exactly these stubs ran (names in byte order).
ran_only() { [ "$(cd ran && printf '%s ' *)" = "$* " ]; }
has_line() { printf '%s\n' "$out" | grep -qxF "$1"; }

new_repo sel
mkdir -p lib skills/c other docs .scratch .claude-plugin .github/workflows tests
for f in lib/a.sh lib/b.sh skills/c/run.sh other/x.txt docs/d.md .scratch/t.md .github/workflows/w.yml \
         GLOSSARY.md CODING_STANDARDS.md CLAUDE.md .claude-plugin/plugin.json \
         tests/page-check.sh tests/page-check.py; do echo x > "$f"; done
TRIALS='tests/conform-trial-setup.sh tests/conform-trial-check.sh tests/conform-rerun-check.sh tests/conventions-trial-seed.sh'
for f in $TRIALS; do echo x > "$f"; done
COVERS=always stub fast 0 0 "fast passed"
COVERS=lib/a.sh stub a 0 0 "a passed"
COVERS='lib/b*.sh' stub b 0 0 "b passed"
COVERS=skills/c stub c 0 0 "c passed"   # a directory
commit base; base="$(git rev-parse HEAD)"

reset; echo y >> lib/a.sh; run --since "$base"
check "since: exit 0 when every selected suite passes" [ "$code" = 0 ]
check "since: an uncommitted change selects the suite whose header names it, plus the always-run one" ran_only a fast
check "since: lists the selected suites, out of how many" first_line "Running 2 of 4 suites for changes since $base: a fast"
check "since: says why the rest were skipped" has_line "Skipped, as no changed file is in their # Covers: header: b c"
check "since: the summary has only the selected suites" [ "$(order)" = "a.test.sh fast.test.sh " ]

reset; echo y > lib/b2.sh; run --since "$base"
check "since: an untracked file selects the suite whose glob matches it" ran_only b fast

reset; echo y >> skills/c/run.sh; commit "c"; run --since "$base"
check "since: a committed change under a header's directory selects its suite" ran_only c fast

reset; rm lib/a.sh; run --since "$base"
check "since: a deleted file selects the suite that covers it" ran_only a fast

reset; echo '# edited' >> tests/b.test.sh; run --since "$base"
check "since: a change to a suite's own file selects that suite" ran_only b fast

reset; echo '# edited' >> tests/all.sh; run --since "$base"
check "since: a change to the runner selects every suite" ran_only a b c fast
check "since: says the runner changed" has_line "Every suite: the runner (tests/all.sh) changed"

reset
for f in docs/d.md .scratch/t.md .github/workflows/w.yml GLOSSARY.md CODING_STANDARDS.md CLAUDE.md .claude-plugin/plugin.json tests/page-check.sh tests/page-check.py; do echo y >> "$f"; done
echo y > docs/new.md; echo y > .scratch/new.md
run --since "$base"
check "since: files on the ignore list select nothing (only the always-run suite ran)" ran_only fast
check "since: with only ignored changes, the skipped line names every other suite" \
  has_line "Skipped, as no changed file is in their # Covers: header: a b c"

for f in $TRIALS; do
  reset; echo y >> "$f"; run --since "$base"
  check "since: a change to $f selects only the always-run suite" ran_only fast
  check "since: $f is not named as unmapped" \
    bash -c 'printf "%s\n" "$1" | grep -q "^Running 1 of 4 suites " && ! printf "%s\n" "$1" | grep -q "no # Covers: header matches"' _ "$out"
done

reset; echo y >> tests/conform-trial-setup.sh; echo y >> lib/a.sh; run --since "$base"
check "since: a trial script with a covered file still selects that file's suite" ran_only a fast

reset; echo y > tests/new-trial.sh; run --since "$base"
check "since: a new script under tests/ that nothing names selects every suite" ran_only a b c fast
check "since: names the new script" has_line "Every suite: no # Covers: header matches tests/new-trial.sh"

reset; echo y >> other/x.txt; echo y >> lib/a.sh; run --since "$base"
check "since: a file no header matches selects every suite" ran_only a b c fast
check "since: names the unmapped file that forced the full run" has_line "Every suite: no # Covers: header matches other/x.txt"
check "since: doesn't name a mapped file as unmapped" bash -c '! printf "%s\n" "$1" | grep -qF "matches lib/a.sh"' _ "$out"

reset; run --since "$base"
check "since: with no changes, the always-run suite still runs" ran_only fast
check "since: with no changes, says so in the count" first_line "Running 1 of 4 suites for changes since $base: fast"

reset; echo y >> lib/a.sh; run --serial --since "$base"
check "since + serial: selects the same suites" ran_only a fast
check "since + serial: runs them one at a time" all_alone a fast
check "since + serial: says both" first_line "Running 2 of 4 suites for changes since $base, one at a time: a fast"

reset; run --since no-such-ref
check "since: a ref git can't resolve exits non-zero" [ "$code" != 0 ]
check "since: a ref git can't resolve runs no suite" [ -z "$(ls ran)" ]
check "since: a ref git can't resolve is named in the error" \
  bash -c 'printf "%s\n" "$1" | grep -qF "can'"'"'t resolve '"'"'no-such-ref'"'"'"' _ "$out"
run --since
check "since: --since without a ref exits 2" [ "$code" = 2 ]
run --since HEAD
check "since: a ref git resolves runs the always-run suite" ran_only fast

reset; COVERS='lib/a.sh lib/gone.sh' stub d 0 0 "d passed"; run --since "$base"
check "stale header: a selective run exits non-zero" [ "$code" != 0 ]
check "stale header: no suite runs" [ -z "$(ls ran)" ]
check "stale header: the error names the suite and the pattern" \
  has_line "tests/all.sh: tests/d.test.sh: the # Covers: pattern 'lib/gone.sh' matches no tracked file"
check "stale header: a pattern that matches is not named" bash -c '! printf "%s\n" "$1" | grep -qF "'"'"'lib/a.sh'"'"'"' _ "$out"
run
check "stale header: a full run doesn't check headers" [ "$code" = 0 ]
check "stale header: a full run runs every suite" ran_only a b c d fast

new_repo selbudget; mkdir lib; echo x > lib/b.sh
COVERS=always stub a 2 0 "all passed"; COVERS=lib/b.sh stub b 0 0 "all passed"; commit base
ALL_BUDGET_SELECTIVE=1 ALL_BUDGET_FULL=100 run --since HEAD
check "since: a selective run is held to the selective budget" \
  bash -c 'printf "%s\n" "$1" | grep -q "^WARNING: the run took [0-9]*s, over its 1s budget$"' _ "$out"
ALL_BUDGET_SELECTIVE=100 ALL_BUDGET_FULL=1 run --since HEAD
check "since: a selective run within its budget has no warning, whatever the full budget" \
  bash -c 'printf "%s\n" "$1" | grep -q "^Total " && ! printf "%s\n" "$1" | grep -q WARNING' _ "$out"
echo x > other.txt; ALL_BUDGET_SELECTIVE=1 ALL_BUDGET_FULL=100 run --since HEAD
check "since: a run that skips no suite is held to the full budget" \
  bash -c 'printf "%s\n" "$1" | grep -q "^Every suite: no # Covers: header matches other.txt$" && ! printf "%s\n" "$1" | grep -q WARNING' _ "$out"
ALL_BUDGET_SELECTIVE=100 ALL_BUDGET_FULL=1 run --since HEAD
check "since: a run that skips no suite warns over the full budget" \
  bash -c 'printf "%s\n" "$1" | grep -q "^WARNING: the run took [0-9]*s, over its 1s budget$"' _ "$out"

# --- --list ---
# The commit guard asks the runner which suites a change selects.

new_repo list; mkdir lib; echo x > lib/a.sh; echo x > lib/b.sh
COVERS=always stub fast 0 0; COVERS=lib/a.sh stub a 0 0; COVERS=lib/b.sh stub b 0 0; commit base
echo y >> lib/b.sh; run --since HEAD --list
check "list: prints only the selected suites' names, one per line" [ "$out" = "$(printf 'b\nfast')" ]
check "list: exits 0" [ "$code" = 0 ]
check "list: runs no suite" [ -z "$(ls ran)" ]
echo x > other.txt; run --list --since HEAD
check "list: an unmapped file lists every suite, with no other line" [ "$out" = "$(printf 'a\nb\nfast')" ]
rm lib/a.sh; git rm -q --cached lib/a.sh; run --since HEAD --list
check "list: a stale header exits non-zero" [ "$code" != 0 ]

[ "$failed" = 0 ] && echo "all passed"
exit "$failed"
