#!/usr/bin/env bash
# Covers: skills/whats-next/ lib/tickets.sh lib/trace-check.sh lib/req-check.sh lib/test-patterns.gitignore
# Tests skills/whats-next/facts.sh: builds small scratch repos, one per repo
# fact, and checks the key=value lines it prints. The decision table itself is a
# prompt, tried by hand (see docs/agents/workflow.md).
#   bash tests/whats-next-facts.test.sh [-j N] [filter ...]
#   SERIAL=1 bash tests/whats-next-facts.test.sh frontier:
# A filter is the start of a case name (`frontier:`); only matching cases run
# facts.sh. The scratch repos are still built, so each case sees the same state.
#
# Each repo starts as a copy of a fixture built once per run: `bare` (one
# commit) or `setup` (one commit with Matt's setup). The cases on a repo change
# it in turn; each case (expect or absent) copies the repo as it stands into
# its own directory and runs facts.sh there as a background job, at most N at
# once (-j N, default: the number of CPUs), while the next states are built.
# Each case's output is buffered and checked and printed in case order once
# all are done. SERIAL=1 (or -j 1) runs each case in the foreground and prints
# as it goes: use it to debug a case that hangs or interferes.

set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FACTS="$ROOT/skills/whats-next/facts.sh"
tmp="$(mktemp -d)"; trap 'kill $(jobs -p) 2>/dev/null; rm -rf "$tmp"' EXIT
FIXTURES="$tmp/fixtures"
FILTERS=()
JOBS="$(nproc 2>/dev/null || echo 1)"
while [ $# -gt 0 ]; do
  case "$1" in
    -j) JOBS="$2"; shift 2 ;;
    *) FILTERS+=("$1"); shift ;;
  esac
done
if [ -n "${SERIAL:-}" ] && [ "$SERIAL" != 0 ]; then JOBS=1; fi
failed=0 ran=0 running=0
NAMES=() KINDS=() KEYS=() WANTS=()

# build_fixture <name> [--setup]: a repo with one commit, in FIXTURES/<name>.
build_fixture() {
  mkdir -p "$FIXTURES/$1"; cd "$FIXTURES/$1" || exit 1
  git init -q -b main; git config core.autocrlf false
  rm -f .git/hooks/*.sample   # fewer files to copy per case; no case runs one
  if [ "${2:-}" = --setup ]; then
    mkdir -p docs/agents
    printf '# Issue tracker\n' > docs/agents/issue-tracker.md
    printf '## Agent skills\n' > CLAUDE.md
  fi
  : > .keep; git add -A; git -c user.name=t -c user.email=t@e commit -q -m init
}
(build_fixture bare) & (build_fixture setup --setup) &
wait %1 && wait %2 || { echo "FAIL - could not build the fixtures"; exit 1; }

new_repo() {   # new_repo <name> [--setup]: a copy of the bare or setup fixture, as $r and the current directory
  local fixture=bare; [ "${2:-}" = --setup ] && fixture=setup
  r="$tmp/$1"; cp -r "$FIXTURES/$fixture" "$r"; cd "$r" || exit 1
}
commit() { git add -A; git -c user.name=t -c user.email=t@e commit -q -m "${1:-c}"; }
merge() { git -c user.name=t -c user.email=t@e merge -q --no-ff -m merge "$1"; }   # merge <branch>, always a merge commit
ticket() {   # ticket <dir> <nn> <status> [blocked-by]
  mkdir -p "$1/issues"
  printf '# %s\n\n**Blocked by:** %s\n\n**Status:** %s\n' "$2" "${4:-none}" "$3" > "$1/issues/$2-t.md"
}
selected() {   # selected <name>: the case matches a filter (or there are none)
  [ "${#FILTERS[@]}" -gt 0 ] || return 0
  local p
  for p in "${FILTERS[@]}"; do [[ "$1" == "$p"* ]] && return 0; done
  return 1
}
expect() { queue expect "$@"; }   # expect <name> <key> <value-regex>
absent() { queue absent "$@"; }   # absent <name> <key> <present-key>: facts.sh printed <present-key> (so it ran) and no <key> line

# queue <kind> <name> <key> <want>: copy $r to the case's own directory and run
# facts.sh there, in the background unless JOBS is 1. <want> is the value regex
# (expect) or the present key (absent).
queue() {
  selected "$2" || return 0
  ran=$((ran + 1))
  local k="$ran" dir="$tmp/case-$ran"
  KINDS[k]="$1" NAMES[k]="$2" KEYS[k]="$3" WANTS[k]="$4"
  cp -r "$r" "$dir"
  if [ "$JOBS" -gt 1 ] && [ "$running" -ge "$JOBS" ]; then wait -n; running=$((running - 1)); fi
  bash "$FACTS" "$dir" > "$dir.out" 2> "$dir.err" &
  if [ "$JOBS" -gt 1 ]; then running=$((running + 1)); else wait $!; report "$k"; fi
}

# report <k>: print case k's stderr, then its result line. Builtin reads only:
# a grep per case is a process start per case.
report() {
  local k="$1" line got="" present=no key="${KEYS[$1]}" want="${WANTS[$1]}" name="${NAMES[$1]}" out=()
  if [ -f "$tmp/case-$k.err" ]; then
    while IFS= read -r line; do printf '%s\n' "$line"; done < "$tmp/case-$k.err"
  fi
  if [ -f "$tmp/case-$k.out" ]; then mapfile -t out < "$tmp/case-$k.out"; fi
  if [ "${KINDS[k]}" = expect ]; then
    for line in "${out[@]+"${out[@]}"}"; do [[ "$line" == "$key="* ]] && { got="$line"; break; }; done
    local re="^$key=$want\$"
    if [[ "$got" =~ $re ]]; then echo "ok   - $name"; else echo "FAIL - $name: got '$got', want $key=$want"; failed=1; fi
    return
  fi
  for line in "${out[@]+"${out[@]}"}"; do
    [[ "$line" == "$key="* ]] && got="${got:+$got$'\n'}$line"
    [[ "$line" == "$want="* ]] && present=yes
  done
  if [ "$present" = no ]; then echo "FAIL - $name: facts.sh printed no $want line"; failed=1
  elif [ -n "$got" ]; then echo "FAIL - $name: got '$got', want no $key line"; failed=1
  else echo "ok   - $name"; fi
}

new_repo nosetup;                                   expect "setup: nothing" setup 'no \(missing: instructions section, issue tracker doc\)'
new_repo setup --setup;                             expect "setup: both signals" setup yes
new_repo gap --setup; rm docs/agents/issue-tracker.md; expect "setup: tracker doc deleted from a setup copy" setup 'no \(missing: issue tracker doc\)'
new_repo crlf --setup; printf '## Agent skills  \r\n' > CLAUDE.md; expect "setup: CRLF and trailing space" setup yes
new_repo halfsetup; printf '## Agent skills\n' > CLAUDE.md; expect "setup: tracker doc missing" setup 'no \(missing: issue tracker doc\)'
new_repo agents; mkdir -p docs/agents; : > docs/agents/issue-tracker.md; printf '## Agent skills\n' > AGENTS.md; expect "setup: AGENTS.md without CLAUDE.md" setup yes

new_repo unconformed --setup;                       expect "conformed: no" conformed no
mkdir -p docs/requirements; : > docs/requirements/README.md; expect "conformed: yes" conformed yes
mkdir -p .scratch/conform; printf '1. aut — Auth — reviewed\n2. bil — Billing — pending\n' > .scratch/conform/progress.md
expect "conform_partial: progress lists a pending Area" conform_partial yes
printf '1. aut — Auth — reviewed\n' > .scratch/conform/progress.md
expect "conform_partial: all reviewed" conform_partial no
printf '# conform: pending areas\n# bil: Billing\n/src/billing/\n' > docs/requirements/.drift-ignore
expect "conform_partial: pending block alone" conform_partial yes

new_repo retire --setup; mkdir -p docs/requirements .scratch/conform; : > docs/requirements/README.md
expect "conform_retire: no progress.md (retired)" conform_retire none
printf '1. aut — Auth — reviewed\n\n## Open items\n\nState: pending\n' > .scratch/conform/progress.md
expect "conform_retire: no section, State: line elsewhere" conform_retire none
legacy() {   # legacy <state> [eol]: progress.md with the section after one holding its own State: line
  local eol="${2:-}"
  sed "s/\$/$eol/" > .scratch/conform/progress.md <<EOF
1. aut — Auth — reviewed

## ADRs

State: kept

## Legacy requirements docs

State: $1

- docs/specs/auth.md
EOF
}
legacy pending;                                     expect "conform_retire: pending" conform_retire pending
legacy drafted;                                     expect "conform_retire: drafted" conform_retire drafted
legacy kept;                                        expect "conform_retire: kept" conform_retire kept
legacy drafted $'\r';                               expect "conform_retire: CRLF progress.md" conform_retire drafted
legacy reviewed;                                    expect "conform_retire: unknown state" conform_retire none
waits() {   # waits <state> <blockers> [eol]: the section with a `Blocked by:` line
  local eol="${3:-}"
  legacy "$1"
  printf 'Blocked by: %s%s\n' "$2" "$eol" >> .scratch/conform/progress.md
}
ticket .scratch/conform 01 resolved; ticket .scratch/conform 02 ready-for-agent
waits pending '01, 02';                             expect "conform_retire: blocked by an open ticket" conform_retire blocked
waits drafted '02' $'\r';                           expect "conform_retire: drafted and blocked, CRLF" conform_retire blocked
waits kept '02';                                    expect "conform_retire: kept is never blocked" conform_retire kept
waits pending 'none';                               expect "conform_retire: Blocked by: none" conform_retire pending
legacy pending; printf '**Blocked by:** 02\n' >> .scratch/conform/progress.md
expect "conform_retire: bold Blocked by:" conform_retire blocked
waits pending '02'; printf 'Blocked by: none\n' >> .scratch/conform/progress.md
expect "conform_retire: the first Blocked by: line counts" conform_retire blocked
legacy pending; printf '\n## Open items\n\nBlocked by: 02\n' >> .scratch/conform/progress.md
expect "conform_retire: Blocked by: outside the section" conform_retire pending
ticket .scratch/conform 02 wontfix
waits pending '01, 02';                             expect "conform_retire: blockers closed, pending" conform_retire pending
waits drafted '01, 02';                             expect "conform_retire: blockers closed, drafted" conform_retire drafted

new_repo claimed --setup; ticket .scratch/f 01 claimed; commit
expect "claimed: lists the ticket" claimed '\.scratch/f/issues/01-t\.md'
expect "dirty: clean tree" dirty no
echo x > code.txt;                                  expect "dirty: other change" dirty yes
rm code.txt; sed -i 's/claimed/claimed /' .scratch/f/issues/01-t.md; expect "dirty: only the claimed ticket edited" dirty no

new_repo branch --setup;                            expect "ahead: on main" ahead 0
expect "remote: none" remote no
git checkout -q -b feat; echo y > a; commit;        expect "ahead: one commit" ahead 1
git remote add origin /nowhere;                     expect "remote: present" remote yes
expect "unpushed: remote but main tracks nothing" unpushed none
expect "upstream: remote but main tracks nothing" upstream none

new_repo nopush --setup;                            expect "unpushed: no remote" unpushed none
expect "upstream: no remote" upstream none
git init -q --bare "$tmp/nopush-origin.git"; git remote add origin "$tmp/nopush-origin.git"
git push -q -u origin main 2>/dev/null;             expect "unpushed: main level with upstream" unpushed 0
expect "upstream: main tracks origin" upstream 'origin/main'
git checkout -q -b feat; echo y > a; commit; git checkout -q main
merge feat
expect "unpushed: branch merged into local main, not pushed" unpushed 2
expect "ahead: zero on main after the merge" ahead 0
git checkout -q -b other;                           expect "unpushed: counts main from another branch" unpushed 2
git update-ref -d refs/remotes/origin/main;         expect "unpushed: tracked ref gone" unpushed none
expect "upstream: tracked ref gone" upstream none

new_repo spec --setup; mkdir -p .scratch/f; echo '# Spec' > .scratch/f/spec.md
expect "spec without tickets" specs_without_tickets 'f'
ticket .scratch/f 01 ready-for-agent;               expect "spec with a ticket" specs_without_tickets none
expect "frontier: first open ticket" frontier '\.scratch/f/issues/01-t\.md'
ticket .scratch/f 02 ready-for-agent "01 (the first)"; expect "frontier: blocked ticket is not it" frontier '\.scratch/f/issues/01-t\.md'
ticket .scratch/f 01 resolved;                      expect "frontier: unblocked once blocker resolved" frontier '\.scratch/f/issues/02-t\.md'
ticket .scratch/f 02 claimed "01";                  expect "frontier: claimed ticket is not frontier" frontier none
ticket .scratch/f 02 resolved "01";                 expect "frontier: all resolved" frontier none

new_repo loose --setup; ticket .scratch/g 01 ready-for-agent; expect "frontier: ticket set with no spec or map" frontier '\.scratch/g/issues/01-t\.md'

ticket .scratch/g 01 needs-triage;                  expect "frontier: needs-triage is not frontier" frontier none
ticket .scratch/g 01 needs-info;                    expect "frontier: needs-info is not frontier" frontier none
ticket .scratch/g 01 ready-for-human;               expect "frontier: ready-for-human is not frontier" frontier none
ticket .scratch/g 01 open;                          expect "frontier: no triage role counts" frontier '\.scratch/g/issues/01-t\.md'

new_repo conform --setup; ticket .scratch/conform 01 needs-triage; ticket .scratch/conform 02 ready-for-agent
expect "frontier: triaged conform issue" frontier '\.scratch/conform/issues/02-t\.md'

new_repo map --setup; mkdir -p .scratch/m; echo '# Map' > .scratch/m/map.md
ticket .scratch/m 01 ready-for-agent;               expect "map: frontier ticket" maps_frontier 'm: \.scratch/m/issues/01-t\.md'
expect "map: not clear while a ticket is open" maps_clear none
ticket .scratch/m 01 resolved;                      expect "map: no open tickets, no spec" maps_clear m
echo '# Spec' > .scratch/m/spec.md;                 expect "map: with a spec it is not a clear map" maps_clear none

new_repo triage --setup; mkdir -p .scratch/i; printf '# Bug\n\nStatus: needs-triage\n' > .scratch/i/bug.md
expect "needs_triage" needs_triage '\.scratch/i/bug\.md'

new_repo traces --setup;                            expect "traces: not conformed" broken_traces none
mkdir -p docs/requirements tests
cat > docs/requirements/README.md <<'EOF'
# Requirements

## Areas

| Code | Area | File | Scope |
|---|---|---|---|
| aut | Authentication | auth.md | Sign-in. |
EOF
printf 'test "req-aut-001 works"\n' > tests/a.test.sh
printf '### req-aut-001: A\n\nThe system shall work.\n\n- Status: implemented\n- Verification: test: tests/a.test.sh "req-aut-001 works"\n' > docs/requirements/auth.md
commit;                                             expect "traces: clean conformed repo" broken_traces none
printf '### req-aut-002: B\n\nThe system shall also work.\n\n- Status: implemented\n- Verification: test: TBD\n' >> docs/requirements/auth.md
expect "traces: an implemented test: TBD requirement counts" broken_traces 1
printf '### req-aut-003: C\n\nThe system shall wait.\n\n- Status: approved\n- Verification: test: TBD\n' >> docs/requirements/auth.md
expect "traces: an approved test: TBD requirement doesn't" broken_traces 1
printf 'test "req-aut-009 typo"\n' > tests/b.test.sh; git add tests/b.test.sh
expect "traces: the count of findings" broken_traces 2
absent "traces: tbd_implemented is gone" tbd_implemented broken_traces
printf '### req-aut-004 No colon\n' >> docs/requirements/auth.md
expect "traces: a trace-check error is an error value" broken_traces 'error \(.*cannot parse requirement heading.*\)'

if [ "$ran" = 0 ]; then echo "no case matches any of: ${FILTERS[*]-}"; exit 1; fi
if [ "$JOBS" -gt 1 ]; then
  wait
  for ((k = 1; k <= ran; k++)); do report "$k"; done
fi
[ "$failed" = 0 ] && echo "all passed" || { echo "FAILED"; exit 1; }
