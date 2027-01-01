#!/usr/bin/env bash
# Covers: skills/ticket-board/ lib/board-changes.pl lib/tickets.sh lib/trace-check.sh lib/paths.sh lib/req-check.sh lib/req-reader.pl lib/test-patterns.gitignore README.md
# Tests skills/ticket-board/board.sh at its command line: builds small scratch
# repos, one per fact, runs the board from the repo root and checks the lines it
# prints. Whitespace is squeezed before matching, so column padding doesn't
# matter. The skill's prompt is tried by hand (see docs/agents/trials.md).
#   bash tests/ticket-board.test.sh [-j N] [filter ...]
#   SERIAL=1 bash tests/ticket-board.test.sh blocked
# A filter is a section name (`blocked`) or the start of a case name
# (`blocked: names`); only the matching sections build their repos and run. The
# sections are listed at the bottom of this file.
#
# Each repo starts as a copy of one fixture, an empty git repo built once per
# run. The cases on a repo change it in turn; each case copies the repo as it
# stands into its own directory and runs its check there as a background job,
# at most N at once (-j N, default: the number of CPUs), while the next states
# are built. Each case's output is buffered and printed in case order once all
# are done. SERIAL=1 (or -j 1) runs each case in the foreground and prints as
# it goes: use it to debug a case that hangs or interferes.

set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BOARD="$ROOT/skills/ticket-board/board.sh"
USAGE="Usage: board.sh [--all] [--html] [--no-open] [feature]"
tmp="$(mktemp -d)"; trap 'kill $(jobs -p) 2>/dev/null; rm -rf "$tmp"' EXIT
FIXTURE="$tmp/fixture"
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
NAMES=()

mkdir -p "$FIXTURE"; git -C "$FIXTURE" init -q -b main; git -C "$FIXTURE" config core.autocrlf false
rm -f "$FIXTURE"/.git/hooks/*.sample   # fewer files to copy per case; no case runs one

# Stubs for every platform's opener, first on PATH, so no case opens a window.
# Each appends the file it was asked to open to $OPEN_LOG, when a case sets it.
OPENER_NAMES=(rundll32.exe open xdg-open)
openers() {   # openers <dir> <script-body>: a stub of each opener in <dir>
  local o
  mkdir -p "$1"
  for o in "${OPENER_NAMES[@]}"; do printf '#!/usr/bin/env bash\n%s\n' "$2" > "$1/$o"; done
  chmod +x "$1"/*
}
# rundll32 logs nothing unless it is asked to open a file, as url.dll's handler.
openers "$tmp/openers" '[ "${0##*/}" != rundll32.exe ] || [ "$1" = url.dll,FileProtocolHandler ] || exit 1
[ -z "${OPEN_LOG:-}" ] || printf "%s\\n" "${!#}" >> "$OPEN_LOG"'
PATH="$tmp/openers:$PATH"
for o in "${OPENER_NAMES[@]}"; do
  [ "$(type -P "$o")" = "$tmp/openers/$o" ] || { echo "FAIL - setup: the $o stub is not first on PATH"; exit 1; }
done

new_repo() {   # new_repo <name>: a copy of the fixture, as $r and the current directory
  r="$tmp/$1"; cp -r "$FIXTURE" "$r"; cd "$r" || exit 1
  args=()
}
commit() { git add -A; git -c user.name=t -c user.email=t@e commit -q -m "${1:-c}"; }
ticket() {   # ticket <dir> <nn> <status> [blocked-by] [title]
  mkdir -p "$1/issues"
  printf '# %s: %s\n\n**Blocked by:** %s\n\n**Status:** %s\n' "$2" "${5:-Ticket $2}" "${4:-none}" "$3" > "$1/issues/$2-t.md"
}
# section <name>: true when no filter is given or a filter names this section.
section() {
  local p
  [ "${#FILTERS[@]}" = 0 ] && return 0
  for p in "${FILTERS[@]}"; do [ "${p%%:*}" = "$1" ] && return 0; done
  return 1
}
# want <name>: true when the case runs (no filter, or its name starts with one).
want() {
  local p
  [ "${#FILTERS[@]}" = 0 ] && return 0
  for p in "${FILTERS[@]}"; do [[ "$1" == "$p"* ]] && return 0; done
  return 1
}

# queue <check> <name> [check-args...]: copy $r to the case's own directory and
# run `<check> <name> [check-args...]` there, in the background unless JOBS is
# 1. The check prints the case's result line with pass or fail. Each public
# check (`has`, `lacks`, …) queues its body, `c_has`, `c_lacks`, …; a case
# with no public check queues its own `c_*` function.
queue() {
  want "$2" || return 0
  ran=$((ran + 1))
  local k="$ran" dir="$tmp/case-$ran"
  NAMES[k]="$2"
  cp -r "$r" "$dir"
  if [ "$JOBS" -gt 1 ] && [ "$running" -ge "$JOBS" ]; then wait -n; running=$((running - 1)); fi
  ( failed=0; cd "$dir" || exit 1; "$@" ) > "$dir.out" 2> "$dir.err" &
  if [ "$JOBS" -gt 1 ]; then running=$((running + 1)); else wait $!; report "$k"; fi
}
# report <k>: print case k's stderr, then its output. Builtin reads only: a
# grep per case is a process start per case.
report() {
  local k="$1" line first=""
  while IFS= read -r line; do printf '%s\n' "$line"; done < "$tmp/case-$k.err"
  while IFS= read -r line; do [ -n "$first" ] || first="$line"; printf '%s\n' "$line"; done < "$tmp/case-$k.out"
  [ -n "$first" ] || echo "FAIL - ${NAMES[k]}: printed no result"
  [[ "$first" == "ok   - "* ]] || failed=1
}

args=()   # arguments for the board; new_repo clears them, and each case keeps the ones set when it was queued
board() { bash "$BOARD" "${args[@]+"${args[@]}"}" | tr -d '\r' | tr -s ' '; }
pass() { echo "ok   - $1"; }
fail() { echo "FAIL - $1: $2"; failed=1; }
has() { queue c_has "$@"; }   # has <name> <line-regex>: some printed line matches the whole regex
c_has() {
  out="$(board)"
  if printf '%s\n' "$out" | grep -Eqx "$2"; then pass "$1"; else fail "$1" "no line matching '$2' in:"$'\n'"$out"; fi
}
lacks() { queue c_lacks "$@"; }   # lacks <name> <regex>: no printed line contains the regex
c_lacks() {
  out="$(board)"
  if [ -z "$out" ]; then fail "$1" "the board printed nothing"
  elif printf '%s\n' "$out" | grep -Eq "$2"; then fail "$1" "unexpected '$2' in:"$'\n'"$out"; else pass "$1"; fi
}
order() { queue c_order "$@"; }   # order <name> <regex>...: the first lines matching each regex appear in this order
c_order() {
  out="$(board)"; local name="$1" prev=0 n re; shift
  for re in "$@"; do
    n="$(printf '%s\n' "$out" | grep -Enx "$re" | head -1 | cut -d: -f1)"
    if [ -z "$n" ] || [ "$n" -le "$prev" ]; then fail "$name" "'$re' out of order in:"$'\n'"$out"; return; fi
    prev="$n"
  done
  pass "$name"
}
exact() { queue c_exact "$@"; }   # exact <name> <expected> [board-args...]: everything printed (stdout and stderr), then `exit <code>`
c_exact() {
  local name="$1" expected="$2"; shift 2
  out="$(bash "$BOARD" "$@" 2>&1; echo "exit $?")"; out="$(printf '%s\n' "$out" | tr -d '\r' | tr -s ' ')"
  if [ "$out" = "$expected" ]; then pass "$name"; else fail "$name" "got:"$'\n'"$out"; fi
}
first_line() { queue c_first_line "$@"; }   # first_line <name> <expected first line>
c_first_line() {
  out="$(board)"
  if [ "$(printf '%s\n' "$out" | head -1)" = "$2" ]; then pass "$1"; else fail "$1" "got:"$'\n'"$out"; fi
}
t_empty() {
  new_repo empty
  exact "empty: one-line message" "No tickets under .scratch/."$'\n'"exit 0"
  mkdir -p .scratch/f; echo '# Spec' > .scratch/f/spec.md
  first_line "empty: a spec alone has no tickets" "No tickets under .scratch/."
  order "empty: a spec alone is still listed with its note" 'f' ' \(spec, no tickets yet\)'
}

t_open() {   # open tickets only, by default
  new_repo open
  ticket .scratch/f 01 resolved "" "Done one"; ticket .scratch/f 02 wontfix "" "Dropped one"
  ticket .scratch/f 03 ready-for-agent "" "Next one"; ticket .scratch/f 04 open "" "Loose one"
  has   "open: a ready-for-agent ticket is listed with its title" ' 03 Next one \[ready-for-agent\].*'
  has   "open: a ticket with no triage role shows as open" ' 04 Loose one \[open\].*'
  lacks "open: resolved is hidden" 'Done one'
  lacks "open: wontfix is hidden" 'Dropped one'
  ticket .scratch/g 01 resolved
  order "open: a feature with no open tickets says so" 'g' ' \(no open tickets\)'
}

t_order() {   # grouping and order
  new_repo order
  ticket .scratch/beta 02 ready-for-agent "" "Beta two"; ticket .scratch/beta 10 ready-for-agent "" "Beta ten"; ticket .scratch/beta 9 ready-for-agent "" "Beta nine"
  ticket .scratch/beta 01 ready-for-agent "" "Beta one"; ticket .scratch/alpha 01 ready-for-agent "" "Alpha one"
  mkdir -p .scratch/nothing; echo '# Notes' > .scratch/nothing/notes.md
  order "order: features by name, tickets by number" 'alpha' ' 01 Alpha one .*' 'beta' ' 01 Beta one .*' ' 02 Beta two .*' ' 9 Beta nine .*' ' 10 Beta ten .*'
  lacks "order: a directory with no tickets is not a feature" '^nothing$'
}

t_blocked() {   # blocked and free
  new_repo blocked
  ticket .scratch/f 01 ready-for-agent "" "First"; ticket .scratch/f 02 claimed "" "Second"
  ticket .scratch/f 03 ready-for-agent "01, 02 (the first two)" "Third"; ticket .scratch/f 04 ready-for-agent "None (can start immediately)" "Fourth"
  has "blocked: names every open blocker" ' 03 Third \[ready-for-agent\] \[blocked by 01, 02\].*'
  has "blocked: no blockers is free, parenthesised text ignored" ' 04 Fourth \[ready-for-agent\] \[free\].*'
  ticket .scratch/f 01 resolved "" "First"
  has "blocked: a resolved blocker no longer blocks" ' 03 Third \[ready-for-agent\] \[blocked by 02\].*'
  ticket .scratch/f 02 wontfix "" "Second"
  has "blocked: free once every blocker is resolved or wontfix" ' 03 Third \[ready-for-agent\] \[free\].*'
}

c_blocker_data() {   # c_blocker_data <name> <expected>: per ticket with blockers, its blockedBy, blockers and broken
  bash "$BOARD" --html --no-open >/dev/null 2>&1
  local got; got="$(raw_page_data | perl -MJSON::PP -0777 -ne '
    my $d = JSON::PP->new->utf8->decode($_);
    print join("", map { "$_->{feature} $_->{number}: [" . join("; ", @{ $_->{blockedBy} }) . "] [" . join("; ", @{ $_->{blockers} }) . "] [" . join("; ", @{ $_->{broken} // [] }) . "]\n" }
      grep { @{ $_->{blockers} } } @{ $d->{tickets} })')"
  if [ "$got" = "$2" ]; then pass "$1"; else fail "$1" "got:"$'\n'"$got"$'\n'"expected:"$'\n'"$2"; fi
}
t_blockers() {   # a blocker is a number in the same Feature or a ticket file's path from the repo root
  new_repo blockers
  local far=app/.scratch/v2-login/issues/07-t.md
  ticket app/.scratch/v2-login 07 claimed "" "Far"
  ticket .scratch/f 01 resolved "" "Done"; ticket .scratch/f 02 ready-for-agent "$far" "By path"
  ticket .scratch/f 03 ready-for-agent '01, `app/.scratch/v2-login/issues/07-t.md` (see 01, 02 (and 03)).' "Mixed"
  ticket .scratch/f 04 ready-for-agent '`.scratch/f/issues/01-t.md`' "Own path"
  has "blockers: a path blocks, shown as Component, Feature and number, and no digit in it is read" ' 02 By path \[ready-for-agent\] \[blocked by app/v2-login 07\]'
  has "blockers: a line mixes numbers and paths, in backticks, with parenthesised text ignored" ' 03 Mixed \[ready-for-agent\] \[blocked by app/v2-login 07\]'
  has "blockers: a path to a resolved ticket of the same Feature doesn't block" ' 04 Own path \[ready-for-agent\] \[free\] \[frontier\]'
  ticket .scratch/g 01 ready-for-agent ".scratch/f/issues/02-t.md" "Root to root"
  has "blockers: a root Feature's blocker is shown by its bare name" ' 01 Root to root \[ready-for-agent\] \[blocked by f 02\]'
  queue c_blocker_data "blockers: the page's data names a cross-Feature blocker and keeps its path" \
    "f 02: [app/v2-login 07] [$far] []
f 03: [app/v2-login 07] [01; $far] []
f 04: [] [01] []
g 01: [f 02] [.scratch/f/issues/02-t.md] []"
  ticket app/.scratch/v2-login 07 wontfix "" "Far"
  has "blockers: a ticket is free once its path blocker is closed, and can be the frontier" ' 02 By path \[ready-for-agent\] \[free\] \[frontier\]'
  new_repo blockers-broken
  ticket .scratch/e 01 resolved "" "Elsewhere"
  ticket .scratch/f 01 ready-for-agent "09" "No number"
  ticket .scratch/f 02 ready-for-agent '`.scratch/e/issues/02-t.md`' "No file"
  ticket .scratch/f 03 ready-for-agent "../e/issues/01-t.md" "Dot dot"
  ticket .scratch/f 04 ready-for-agent ".scratch/f/../e/issues/01-t.md" "Dot dot inside"
  ticket .scratch/f 05 ready-for-agent "e ticket 01, which edits it" "Prose"
  ticket .scratch/f 06 ready-for-agent "None - can start immediately" "Free"
  has "blockers: a number with no ticket is broken and blocks" ' 01 No number \[ready-for-agent\] \[blocked by 09 \(broken\)\]'
  has "blockers: a path with no ticket is broken and blocks" ' 02 No file \[ready-for-agent\] \[blocked by \.scratch/e/issues/02-t\.md \(broken\)\]'
  has "blockers: a relative path is broken" ' 03 Dot dot \[ready-for-agent\] \[blocked by \.\./e/issues/01-t\.md \(broken\)\]'
  has "blockers: a path holding ../ is broken even when it reaches a file" ' 04 Dot dot inside \[ready-for-agent\] \[blocked by \.scratch/f/\.\./e/issues/01-t\.md \(broken\)\]'
  has "blockers: any other form is broken" ' 05 Prose \[ready-for-agent\] \[blocked by e ticket 01 \(broken\), which edits it \(broken\)\]'
  has "blockers: a broken blocker keeps its ticket off the frontier" ' 06 Free \[ready-for-agent\] \[free\] \[frontier\]'
  queue c_blocker_data "blockers: the page's data lists the broken ones" \
    "f 01: [09 (broken)] [09] [09]
f 02: [.scratch/e/issues/02-t.md (broken)] [.scratch/e/issues/02-t.md] [.scratch/e/issues/02-t.md]
f 03: [../e/issues/01-t.md (broken)] [../e/issues/01-t.md] [../e/issues/01-t.md]
f 04: [.scratch/f/../e/issues/01-t.md (broken)] [.scratch/f/../e/issues/01-t.md] [.scratch/f/../e/issues/01-t.md]
f 05: [e ticket 01 (broken); which edits it (broken)] [e ticket 01; which edits it] [e ticket 01; which edits it]"
}

t_frontier() {
  new_repo frontier
  ticket .scratch/a 01 resolved; ticket .scratch/a 02 claimed; ticket .scratch/a 03 ready-for-agent "02"; ticket .scratch/a 04 ready-for-agent
  ticket .scratch/b 01 needs-triage; ticket .scratch/b 02 open
  has   "frontier: the first unblocked ready ticket is marked" ' 04 Ticket 04 \[ready-for-agent\] \[free\] \[frontier\]'
  has   "frontier: a blocked ticket is not marked" ' 03 Ticket 03 \[ready-for-agent\] \[blocked by 02\]'
  has   "frontier: a free claimed ticket is not marked" ' 02 Ticket 02 \[claimed\] \[free\]'
  has   "frontier: needs-triage is passed over for the next ticket" ' 02 Ticket 02 \[open\] \[free\] \[frontier\]'
  ticket .scratch/a 02 resolved
  has   "frontier: moves to the ticket a resolved blocker frees" ' 03 Ticket 03 \[ready-for-agent\] \[free\] \[frontier\]'
  has   "frontier: leaves the later ticket when an earlier one is freed" ' 04 Ticket 04 \[ready-for-agent\] \[free\]'
}

c_notes_unnumbered() {
  out="$(bash "$BOARD" 2>&1 | tr -d '\r' | tr -s ' ')"
  if [ "$(printf '%s\n' "$out" | head -1)" = "Tickets: 2 open, 0 closed" ] && ! printf '%s\n' "$out" | grep -q 'Notes\|error'; then
    pass "$1"; else fail "$1" "got:"$'\n'"$out"; fi
}
t_notes() {   # files in issues/ that are not tickets
  new_repo notes; mkdir -p .scratch/f/issues
  printf '# 01: Waits\n\nBlocked by: 02\n\nStatus: ready-for-agent\n' > .scratch/f/issues/01-a.md
  printf '# 02: Asks\n\nStatus: needs-info\n' > .scratch/f/issues/02-b.md
  printf '# Notes\n\nStatus: ready-for-agent\n' > .scratch/f/issues/notes.md
  queue c_notes_unnumbered "notes: an unnumbered file is not a ticket"
  lacks "notes: no frontier" '\[frontier\]'
}

t_fields() {   # Status and Type lines
  new_repo fields; mkdir -p .scratch/f/issues
  printf '# 01: Plain\r\n\r\nStatus: needs-info\r\n' > .scratch/f/issues/01-plain.md
  printf '# 02: Bold\n\n**Status:** ready-for-human\n' > .scratch/f/issues/02-bold.md
  printf '# 03: Missing\n\nNo status here.\n' > .scratch/f/issues/03-missing.md
  printf '# 04 - Typed\n\nType: research\nStatus: claimed\n' > .scratch/f/issues/04-typed.md
  printf '# 05: Bold type\n\n**Type:** grilling\n**Status:** claimed\n' > .scratch/f/issues/05-boldtype.md
  has "fields: plain Status (CRLF)" ' 01 Plain \[needs-info\] \[free\]'
  has "fields: bold Status" ' 02 Bold \[ready-for-human\] \[free\]'
  has "fields: no Status shows as open, unknown" ' 03 Missing \[unknown\] \[free\]( \[frontier\])?'
  has "fields: Type is shown" ' 04 Typed \[claimed\] \[type: research\] \[free\]'
  has "fields: bold Type is shown" ' 05 Bold type \[claimed\] \[type: grilling\] \[free\]'
}

t_summary() {   # summary line
  new_repo summary
  ticket .scratch/a 01 resolved; ticket .scratch/a 02 wontfix; ticket .scratch/a 03 claimed
  ticket .scratch/b 01 ready-for-agent; ticket .scratch/b 02 resolved; printf '# 03: No status\n' > .scratch/b/issues/03-n.md
  first_line "summary: first line counts open and closed (wontfix is closed)" "Tickets: 3 open, 3 closed"
}

t_all() {   # --all adds resolved and wontfix tickets
  new_repo all
  ticket .scratch/f 01 resolved "" "Done one"; ticket .scratch/f 02 wontfix "" "Dropped one"; ticket .scratch/f 03 claimed "" "Doing one"
  ticket .scratch/g 01 resolved "" "Gone one"
  args=(--all)
  has   "all: a resolved ticket is listed" ' 01 Done one \[resolved\].*'
  has   "all: a wontfix ticket is listed" ' 02 Dropped one \[wontfix\].*'
  has   "all: open tickets are still listed" ' 03 Doing one \[claimed\].*'
  order "all: a feature with only closed tickets lists them" 'g' ' 01 Gone one \[resolved\].*'
  lacks "all: no feature says it has no open tickets" 'no open tickets'
  first_line "all: the summary counts open and closed as before" "Tickets: 1 open, 3 closed"
  ticket .scratch/f 04 ready-for-agent "" "Later one"; ticket .scratch/f 02 wontfix "04" "Dropped one"
  has   "all: a closed ticket has no blocked or free marker" ' 02 Dropped one \[wontfix\]'
}

t_feature() {   # one feature by name
  new_repo feature
  ticket .scratch/alpha 01 ready-for-agent "" "Alpha one"; ticket .scratch/alpha 02 resolved "" "Alpha two"
  ticket .scratch/beta 01 claimed "" "Beta one"; ticket .scratch/beta 02 wontfix
  args=(beta)
  has   "feature: the named feature is shown" ' 01 Beta one \[claimed\].*'
  lacks "feature: other features are not shown" 'alpha|Alpha one'
  first_line "feature: the summary counts only that feature" "Tickets: 1 open, 1 closed"
  args=(--all alpha)
  has   "feature: --all and a feature combine" ' 02 Alpha two \[resolved\].*'
  lacks "feature: --all and a feature still hide the others" 'beta'
  args=(beta/)
  has   "feature: a trailing slash on the name is accepted" ' 01 Beta one \[claimed\].*'
  exact "feature: an unknown name lists the known features" \
    "No feature named 'gamma' under .scratch/. Known features: alpha, beta."$'\n'"exit 1" gamma
  exact "feature: an empty name is an unknown name" \
    "No feature named '' under .scratch/. Known features: alpha, beta."$'\n'"exit 1" ""
  exact "feature: an unknown option prints the usage" "$USAGE"$'\n'"exit 2" --open
  exact "feature: a second name prints the usage" "$USAGE"$'\n'"exit 2" alpha beta
}

t_kinds() {   # features charted with a map, and Specs with no tickets
  new_repo kinds
  mkdir -p .scratch/mapped .scratch/planned .scratch/charted
  echo '# Map' > .scratch/mapped/map.md
  ticket .scratch/mapped 01 resolved "" "Asked"; ticket .scratch/mapped 02 ready-for-agent "01" "Answer next"
  echo '# Spec' > .scratch/planned/spec.md
  echo '# Map' > .scratch/charted/map.md
  order "kinds: a feature with a map is listed with its tickets" 'mapped' ' 02 Answer next \[ready-for-agent\] \[free\] \[frontier\]'
  order "kinds: a Spec with no tickets is listed with a note" 'planned' ' \(spec, no tickets yet\)'
  order "kinds: a map with no tickets is listed with a note" 'charted' ' \(map, no tickets yet\)'
  first_line "kinds: the summary counts only tickets" "Tickets: 1 open, 1 closed"
  args=(planned)
  order "kinds: a Spec with no tickets can be named" 'No tickets under .scratch/planned/.' 'planned' ' \(spec, no tickets yet\)'
  exact "kinds: an unknown name lists every kind of feature" \
    "No feature named 'gamma' under .scratch/. Known features: charted, mapped, planned."$'\n'"exit 1" gamma
  # A Spec closed without tickets: its own Status line.
  new_repo kinds-closed
  mkdir -p .scratch/done .scratch/emboldened .scratch/dropped .scratch/readied .scratch/ticketed
  printf '# Spec\n\nStatus: resolved\n' > .scratch/done/spec.md
  printf '# Spec\n\n**Status:** resolved\n' > .scratch/emboldened/spec.md
  printf '# Spec\n\n**Status:** wontfix\n' > .scratch/dropped/spec.md
  printf '# Spec\n\n**Status:** ready-for-agent\n' > .scratch/readied/spec.md
  printf '# Spec\n\n**Status:** resolved\n' > .scratch/ticketed/spec.md
  ticket .scratch/ticketed 01 ready-for-agent "" "Still to do"
  order "kinds: a resolved Spec with no tickets is listed as resolved" 'done' ' \(spec resolved, no tickets\)'
  order "kinds: a wontfix Spec with no tickets is listed as wontfix" 'dropped' ' \(spec wontfix, no tickets\)'
  order "kinds: a ready-for-agent Spec keeps the no-tickets-yet note" 'readied' ' \(spec, no tickets yet\)'
  order "kinds: a resolved Spec with tickets lists its tickets" 'ticketed' ' 01 Still to do \[ready-for-agent\] \[free\] \[frontier\]'
  args=(--all)
  order "kinds: --all lists a resolved Spec as resolved" 'done' ' \(spec resolved, no tickets\)'
  args=(done)
  order "kinds: a resolved Spec can be named" 'No tickets under .scratch/done/.' 'done' ' \(spec resolved, no tickets\)'
  args=(ticketed)
  lacks "kinds: a resolved Spec with tickets has no note" '\((spec|no open tickets)'
  args=(emboldened)
  order "kinds: a bold resolved Status on a Spec is read too" 'emboldened' ' \(spec resolved, no tickets\)'
}

# The data embedded in the written page, canonical JSON (keys sorted), or `none` with no page.
PAGE=.scratch/.status/index.html
page_data() {
  [ -f "$PAGE" ] || { echo none; return; }
  raw_page_data | canonical
}
# The data embedded in the written page, as written.
raw_page_data() { sed -n '/<script type="application\/json" id="board-data">/,/<\/script>/p' "$PAGE" | sed '1d;$d'; }
# The generation time and the version differ from run to run, so they are left out of what is compared.
canonical() { perl -MJSON::PP -0777 -ne 'my $j = JSON::PP->new->utf8->canonical; my $d = $j->decode($_); delete @$d{"generated", "version"}; print $j->encode($d)'; }
# The version file beside the page, a script that sets `boardLatest` to JSON.
VERSION_FILE=.scratch/.status/version.js
page_version() { raw_page_data | perl -MJSON::PP -0777 -ne 'print JSON::PP->new->utf8->decode($_)->{version} // "none"'; }
latest_version() { perl -MJSON::PP -0777 -ne '/^window\.boardLatest = (\{.*\});\n\z/ and print JSON::PP->new->utf8->decode($1)->{version} // "none"' "$VERSION_FILE"; }
data() { queue c_data "$@"; }   # data <name> <expected-json> [board-args...]: runs the board, then compares the page's data
c_data() {
  local name="$1" expected got root; root="$(pwd -W 2>/dev/null || pwd)"
  expected="$(printf '%s' "${2//@ROOT@/$root}" | canonical)"; shift 2
  bash "$BOARD" "$@" >/dev/null 2>&1; got="$(page_data)"
  if [ "$got" = "$expected" ]; then pass "$name"; else fail "$name" "got:"$'\n'"$got"$'\n'"expected:"$'\n'"$expected"; fi
}

# The text the page holds for each ticket is the ticket file, byte for byte.
c_html_texts() {   # c_html_texts <name> <number of tickets>
  bash "$BOARD" --html --no-open >/dev/null 2>&1
  [ -f "$PAGE" ] || { fail "$1" "no page"; return; }
  local got
  got="$(perl -MJSON::PP -0777 -e '
    open my $h, "<:raw", $ARGV[0] or die; my $page = <$h>;
    my ($data, $texts) = map {
      $page =~ m{<script type="application/json" id="$_">\n(.*?)\n</script>}s or die "no $_\n";
      JSON::PP->new->utf8->decode($1) } "board-data", "board-texts";
    my @wrong;
    for my $t (@{ $data->{tickets} }) {
      open my $f, "<:raw", $t->{path} or die "no file $t->{path}\n"; my $want = <$f> // ""; utf8::decode($want);
      push @wrong, $t->{path} unless defined $texts->{ $t->{path} } && $texts->{ $t->{path} } eq $want;
    }
    print scalar(@{ $data->{tickets} }), " tickets, ", scalar(keys %$texts), " texts, wrong: @wrong";
  ' "$PAGE" 2>&1)"
  if [ "$got" = "$2 tickets, $2 texts, wrong: " ]; then pass "$1"; else fail "$1" "$got"; fi
}

# Per Feature, in order, which of a Spec and a map the data names (a wrong path says so), then
# how many texts the page holds and which differ from their file.
c_html_docs() {   # c_html_docs <name> <expected>
  bash "$BOARD" --html --no-open >/dev/null 2>&1
  [ -f "$PAGE" ] || { fail "$1" "no page"; return; }
  got="$(perl -MJSON::PP -e '
    binmode STDOUT;
    open my $h, "<:raw", $ARGV[0] or die; my $page = do { local $/; <$h> };
    my ($data, $texts) = map {
      $page =~ m{<script type="application/json" id="$_">\n(.*?)\n</script>}s or die "no $_\n";
      JSON::PP->new->utf8->decode($1) } "board-data", "board-texts";
    for my $f (@{ $data->{features} }) {
      my @has = map { !defined $f->{$_} ? () : $f->{$_} eq "$f->{path}/$_.md" ? $_ : "$_=$f->{$_}" } "spec", "map";
      print join(" ", $f->{name}, @has), $f->{path} eq ".scratch/$f->{name}" ? "" : " path=$f->{path}", "; ";
    }
    my @wrong;
    for my $path (sort keys %$texts) {
      my $t = $texts->{$path}; utf8::encode($t);
      open my $file, "<:raw", $path or do { push @wrong, $path; next };
      push @wrong, $path if (do { local $/; <$file> } // "") ne $t;
    }
    print scalar(keys %$texts), " texts, wrong:", (@wrong ? " @wrong" : "");
  ' "$PAGE" 2>&1)"
  if [ "$got" = "$2" ]; then pass "$1"; else fail "$1" "$got"; fi
}

# The html cases that read the page without writing it read the one the repo's
# state holds: the html sections run the board with --html between cases.
c_html_path() {
  out="$(bash "$BOARD" --html | tr -d '\r')"
  if printf '%s\n' "$out" | tail -1 | grep -Eqx 'Page: .*/\.scratch/\.status/index\.html' && [ -f "$PAGE" ] \
    && [ "$(printf '%s\n' "$out" | head -1)" = "Tickets: 3 open, 2 closed" ]; then
    pass "$1"; else fail "$1" "got:"$'\n'"$out"; fi
}
c_html_terminal() {   # c_html_terminal <name> [board-args...]: --html only adds the page's path
  local name="$1" plain got; shift
  plain="$(bash "$BOARD" "$@" | tr -d '\r')"
  got="$(bash "$BOARD" --html --no-open "$@" | tr -d '\r')"
  if [ -n "$plain" ] && [[ "$got" == "$plain"$'\n\n'"Page: "* ]]; then pass "$name"
  else fail "$name" "without --html:"$'\n'"$plain"$'\n'"with it:"$'\n'"$got"; fi
}
c_html_rewritten() {
  echo stale > "$PAGE"; bash "$BOARD" --html >/dev/null
  if [ "$(page_data)" != none ] && ! grep -q '^stale$' "$PAGE"; then pass "$1"; else fail "$1" "page still stale"; fi
}
c_html_generated() {
  if grep -Eq 'Generated [0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2} UTC' "$PAGE"; then pass "$1"
  else fail "$1" "no generation time in the page"; fi
}
c_html_external() {
  if [ ! -f "$PAGE" ] || grep -Eiq 'https?://|//[a-z0-9.-]+\.[a-z]|<link|src=|@import|url\(' "$PAGE"; then fail "$1" "$(grep -Ein 'https?://|<link|src=|@import|url\(' "$PAGE")"
  else pass "$1"; fi
}
c_html_clean() {
  rm -rf .scratch/.status; bash "$BOARD" --html --all >/dev/null
  if [ -f "$PAGE" ] && [ -f "$VERSION_FILE" ] && [ -z "$(git status --porcelain)" ]; then pass "$1"; else fail "$1" "$(git status --porcelain)"; fi
}
c_html_ignored() {
  if git -C "$ROOT" check-ignore -q --no-index .scratch/.status/index.html; then pass "$1"; else fail "$1" "not ignored"; fi
}
c_html_gitignore_back() {   # the repo's state holds the page and its .gitignore; this copy drops the .gitignore
  rm .scratch/.status/.gitignore
  local before; before="$(git status --porcelain)"
  bash "$BOARD" --html >/dev/null
  if [ -n "$before" ] && [ -f .scratch/.status/.gitignore ] && [ -z "$(git status --porcelain)" ]; then pass "$1"
  else fail "$1" "status before the run '$before', after '$(git status --porcelain)'"; fi
}
c_html_not_feature() {
  bash "$BOARD" --html >/dev/null; out="$(board)"
  if [ -d .scratch/.status ] && ! printf '%s\n' "$out" | grep -q '^\.status'; then pass "$1"; else fail "$1" "got:"$'\n'"$out"; fi
}
c_html_unknown() {
  rm -rf .scratch/.status; out="$(bash "$BOARD" --html nope 2>&1)"
  if [[ "$out" != *"No feature named 'nope'"* ]]; then fail "$1" "no unknown-feature message in:"$'\n'"$out"
  elif [ ! -e "$PAGE" ]; then pass "$1"; else fail "$1" "page written"; fi
}
c_html_spec_note() {
  bash "$BOARD" --html >/dev/null 2>&1
  note="$(raw_page_data | perl -MJSON::PP -0777 -ne 'my $f = JSON::PP->new->utf8->decode($_)->{features}[0]; print "$f->{note}; ", ($f->{specClosed} ? "closed" : "open")')"
  if [ "$note" = "spec resolved, no tickets; closed" ]; then pass "$1"; else fail "$1" "note '$note'"; fi
}
c_html_escaped() {
  local raw texts; raw="$(raw_page_data)"; texts="$(sed -n '/id="board-texts">/,/<\/script>/p' "$PAGE" | sed '1d;$d')"
  if [[ "$raw" == *Ends* && "$texts" == *Ends* && "$raw$texts" != *[\<\>\&]* ]]; then pass "$1"
  else fail "$1" "data:"$'\n'"$raw"; fi
}
t_html() {   # --html writes the data page
  new_repo html
  ticket .scratch/a 01 resolved "" "Done one"; ticket .scratch/a 02 ready-for-agent "03 (the third)" "Waits"
  printf '# 03: Says "hi" & </script>\n\n**Type:** research\n\n**Status:** claimed\n' > .scratch/a/issues/03-t.md
  ticket .scratch/b 01 wontfix "" "Dropped"; printf '# 02: Loose\n' > .scratch/b/issues/02-t.md
  mkdir -p .scratch/c; echo '# Spec' > .scratch/c/spec.md
  commit
  local a2='{"feature":"a","path":".scratch/a/issues/02-t.md","number":"02","title":"Waits","status":"ready-for-agent","type":null,"open":true,"blockedBy":["03"],"blockers":["03"],"frontier":false,"noStatus":false,"criteria":null}'
  local a3='{"feature":"a","path":".scratch/a/issues/03-t.md","number":"03","title":"Says \"hi\" & </script>","status":"claimed","type":"research","open":true,"blockedBy":[],"blockers":[],"frontier":false,"noStatus":false,"criteria":null}'
  local b2='{"feature":"b","path":".scratch/b/issues/02-t.md","number":"02","title":"Loose","status":"unknown","type":null,"open":true,"blockedBy":[],"blockers":[],"frontier":true,"noStatus":true,"criteria":null}'
  local a1='{"feature":"a","path":".scratch/a/issues/01-t.md","number":"01","title":"Done one","status":"resolved","type":null,"open":false,"blockedBy":[],"blockers":[],"frontier":false,"noStatus":false,"criteria":null}'
  local b1='{"feature":"b","path":".scratch/b/issues/01-t.md","number":"01","title":"Dropped","status":"wontfix","type":null,"open":false,"blockedBy":[],"blockers":[],"frontier":false,"noStatus":false,"criteria":null}'
  local fa='{"name":"a","path":".scratch/a","spec":null,"map":null,"note":null,"specClosed":false,"next":null}'
  local fb='{"name":"b","path":".scratch/b","spec":null,"map":null,"note":null,"specClosed":false,"next":"/implement .scratch/b/issues/02-t.md"}'
  local fc='{"name":"c","path":".scratch/c","spec":".scratch/c/spec.md","map":null,"note":"spec, no tickets yet","specClosed":false,"next":null}'
  local abc="[$fa,$fb,$fc]"
  queue c_html_path "html: prints the page's path, and the page is there"
  local rest="\"features\":$abc,\"counts\":{\"open\":3,\"closed\":2},\"tickets\":[$a1,$a2,$a3,$b1,$b2]}"
  local every="{\"root\":\"@ROOT@\",\"start\":null,$rest"
  data "html: the data holds every ticket, closed ones too" "$every" --html
  data "html: --all leaves the data the same" "$every" --html --all
  data "html: a feature argument leaves the data whole and sets the start Feature" "{\"root\":\"@ROOT@\",\"start\":\"b\",$rest" --html b
  data "html: --all and a feature argument do the same" "{\"root\":\"@ROOT@\",\"start\":\"c\",$rest" --html --all c/
  queue c_html_terminal "html: the terminal board is the same as without --html"
  queue c_html_terminal "html: with --all too" --all
  queue c_html_terminal "html: with a feature too" b
  queue c_html_terminal "html: with --all and a feature too" --all b
  queue c_html_terminal "html: with a feature that has no tickets too" c
  bash "$BOARD" --html >/dev/null   # the page the next cases read
  queue c_html_rewritten "html: the page is rewritten on every run"
  queue c_html_generated "html: the page shows when it was generated"
  queue c_html_external "html: the page names no external resource"
  queue c_html_clean "html: no ticket file changes and the tree stays clean"
  queue c_html_ignored "html: this repo's .gitignore ignores the page"
  queue c_html_gitignore_back "html: a page directory without its .gitignore gets it back"
  queue c_html_not_feature "html: the page's directory is not a feature"
  queue c_html_unknown "html: an unknown feature writes no page"
  new_repo html-closed; mkdir -p .scratch/d; printf '# Spec\n\n**Status:** resolved\n' > .scratch/d/spec.md
  queue c_html_spec_note "html: a resolved Spec's note is in the data"
  # Specs and maps: one of each, both, neither, and one with no tickets. One name has a space.
  new_repo html-docs
  ticket .scratch/both 01 claimed; ticket .scratch/neither 01 claimed; ticket ".scratch/the map" 01 claimed
  printf '# Spec\r\n\r\n"q" \\n \ttab caf\xc3\xa9 </script> & @@DATA@@\r\n' > .scratch/both/spec.md
  printf '# Map\n\nno final newline' > .scratch/both/map.md
  : > ".scratch/the map/map.md"
  mkdir -p .scratch/only; printf '# Only a Spec\n' > .scratch/only/spec.md
  queue c_html_docs "html: each Feature's path, and its Spec's and map's text, are in the data" \
    "both spec map; neither; only spec; the map map; 7 texts, wrong:"
  new_repo html-chars; mkdir -p .scratch/a/issues
  printf '# 01: Back\\slash\ttab caf\xc3\xa9 \xe2\x80\x94 dash\n\n**Status:** claimed\n' > .scratch/a/issues/01-t.md
  printf '# 02: Ends </script> <b> & more\n\n**Status:** claimed\n' > .scratch/a/issues/02-t.md
  local c1='{"feature":"a","path":".scratch/a/issues/01-t.md","number":"01","title":"Back\\slash\ttab café — dash","status":"claimed","type":null,"open":true,"blockedBy":[],"blockers":[],"frontier":false,"noStatus":false,"criteria":null}'
  local c2='{"feature":"a","path":".scratch/a/issues/02-t.md","number":"02","title":"Ends </script> <b> & more","status":"claimed","type":null,"open":true,"blockedBy":[],"blockers":[],"frontier":false,"noStatus":false,"criteria":null}'
  data "html: a backslash, a tab and non-ASCII round-trip" \
    "{\"root\":\"@ROOT@\",\"start\":null,\"features\":[{\"name\":\"a\",\"path\":\".scratch/a\",\"spec\":null,\"map\":null,\"note\":null,\"specClosed\":false,\"next\":null}],\"counts\":{\"open\":2,\"closed\":0},\"tickets\":[$c1,$c2]}" --html
  bash "$BOARD" --html >/dev/null   # the page the next case reads
  queue c_html_escaped "html: the data holds no raw <, > or &"
  queue c_html_texts "html: titles with awkward characters leave each text whole" 2
  # Texts as they can be on disk: CRLF, quotes, backslashes, tabs, non-ASCII, a closing
  # script tag, no final newline, nothing at all, and two tickets with one number.
  new_repo html-texts; mkdir -p .scratch/a/issues
  printf '# 01: Lines\r\n\r\n**Status:** claimed\r\n\r\n"q" \\n \\ \ttab caf\xc3\xa9 </script> <!-- & @@DATA@@ @@GENERATED@@\r\n' > .scratch/a/issues/01-crlf.md
  printf '# 01: Twin\n\nStatus: claimed\n\nno final newline' > .scratch/a/issues/01-twin.md
  : > .scratch/a/issues/02-empty.md
  printf '# 03: Waits\n\n**Blocked by:** 01, 09\n\n**Status:** claimed\n\n\n' > .scratch/a/issues/03-waits.md
  queue c_html_texts "html: every text round-trips exactly" 4
  local t1='{"feature":"a","path":".scratch/a/issues/01-crlf.md","number":"01","title":"Lines","status":"claimed","type":null,"open":true,"blockedBy":[],"blockers":[],"frontier":false,"noStatus":false,"criteria":null}'
  local t2='{"feature":"a","path":".scratch/a/issues/01-twin.md","number":"01","title":"Twin","status":"claimed","type":null,"open":true,"blockedBy":[],"blockers":[],"frontier":false,"noStatus":false,"criteria":null}'
  local t3='{"feature":"a","path":".scratch/a/issues/02-empty.md","number":"02","title":null,"status":"unknown","type":null,"open":true,"blockedBy":[],"blockers":[],"frontier":true,"noStatus":true,"criteria":null}'
  local t4='{"feature":"a","path":".scratch/a/issues/03-waits.md","number":"03","title":"Waits","status":"claimed","type":null,"open":true,"blockedBy":["01","09 (broken)"],"blockers":["01","09"],"frontier":false,"noStatus":false,"criteria":null,"broken":["09"]}'
  data "html: an empty ticket, a shared number and a blocker that doesn't exist" \
    "{\"root\":\"@ROOT@\",\"start\":null,\"features\":[{\"name\":\"a\",\"path\":\".scratch/a\",\"spec\":null,\"map\":null,\"note\":null,\"specClosed\":false,\"next\":\"/implement .scratch/a/issues/02-empty.md\"}],\"counts\":{\"open\":4,\"closed\":0},\"tickets\":[$t1,$t2,$t3,$t4]}" --html
}

# Runs the board with the clock's whole second held, so that every write falls in the same one.
c_versions_differ() {
  local first second generated
  mkdir "$PWD.lib"
  printf 'package OneSecond;\nBEGIN { *CORE::GLOBAL::time = sub () { 1800000000 } }\n1;\n' > "$PWD.lib/OneSecond.pm"
  PERL5LIB="$PWD.lib" PERL5OPT=-MOneSecond bash "$BOARD" --html --no-open >/dev/null
  first="$(page_version) $(latest_version)"; generated="$(raw_page_data | grep -o '"generated":[0-9]*')"
  PERL5LIB="$PWD.lib" PERL5OPT=-MOneSecond bash "$BOARD" --html --no-open >/dev/null
  second="$(page_version) $(latest_version)"
  if [ "$generated" != '"generated":1800000000' ] || [ "$(raw_page_data | grep -o '"generated":[0-9]*')" != "$generated" ]; then
    fail "$1" "the two writes were not in the same second"
  elif [ "$first" != "$second" ] && [[ "$first $second" != *none* ]] \
    && [ -n "${first% *}" ] && [ "${first% *}" = "${first#* }" ] && [ "${second% *}" = "${second#* }" ]; then pass "$1"
  else fail "$1" "page and version file: '$first', then '$second'"; fi
}
page_files() { ls -A .scratch/.status | tr '\n' ' '; }   # what is in the page's directory
PAGE_FILES=".gitignore index.html version.js watch "
# The disk fills up as the board finishes its nth file: that close fails. Or, with `rename`, no
# file can be replaced. The repo's state holds a page.
c_write_fails() {   # c_write_fails <name> <n|rename>
  local before after code
  mkdir "$PWD.lib"
  cat > "$PWD.lib/DiskFull.pm" <<'EOF'
package DiskFull;
my $left = $ENV{DISK_FULL_AT} =~ /^\d+$/ ? $ENV{DISK_FULL_AT} : 0;
BEGIN {
  *CORE::GLOBAL::close = sub (;*) {
    my $file = ref $_[0] ? $_[0] : caller() . "::$_[0]";
    no strict "refs";
    my $ok = CORE::close($file);
    return $ok if caller() ne "main" || --$left;
    $! = 28;
    return 0;
  };
  *CORE::GLOBAL::rename = sub { $! = 13; return 0 } if $ENV{DISK_FULL_AT} eq "rename";
}
1;
EOF
  before="$(cksum "$PAGE" "$VERSION_FILE")"
  ticket .scratch/a 02 claimed
  DISK_FULL_AT="$2" PERL5LIB="$PWD.lib" PERL5OPT=-MDiskFull bash "$BOARD" --html --no-open >/dev/null 2>"$PWD.said"; code=$?
  after="$(cksum "$PAGE" "$VERSION_FILE")"
  if [ "$code" = 0 ] || ! grep -Eq 'cannot (write|replace)' "$PWD.said"; then fail "$1" "the write didn't fail (exit $code): $(cat "$PWD.said")"
  elif [ "$before" != "$after" ]; then fail "$1" "before:"$'\n'"$before"$'\n'"after:"$'\n'"$after"
  elif [ "$(page_files)" != "$PAGE_FILES" ]; then fail "$1" "left behind: $(page_files)"
  else pass "$1"; fi
}
c_two_at_once() {
  local i p codes="" want
  bash "$BOARD" --html --no-open >/dev/null; want="$(page_data)"   # this copy's own path is in it
  for i in 1 2 3; do
    bash "$BOARD" --html --no-open >/dev/null 2>>"$PWD.said" & p=$!
    bash "$BOARD" --html --no-open >/dev/null 2>>"$PWD.said"; codes+="$? "
    wait "$p"; codes+="$? "
    if [ "$want" = none ] || [ "$(page_data)" != "$want" ] || [ "$(tail -1 "$PAGE")" != "</html>" ] || [ "$(latest_version)" != "$(page_version)" ]; then
      fail "$1" "round $i left a page that isn't whole, or another version file"; return
    fi
  done
  if [ "$codes" != "0 0 0 0 0 0 " ]; then fail "$1" "exit codes $codes: $(cat "$PWD.said")"
  elif [ "$(page_files)" != "$PAGE_FILES" ]; then fail "$1" "left behind: $(page_files)"
  else pass "$1"; fi
}
# One run is held between putting its page in place and its version file, while another runs whole.
c_overtaken() {
  local p i held
  mkdir "$PWD.lib"
  cat > "$PWD.lib/Held.pm" <<'EOF'
package Held;
my $calls = 0;
BEGIN {
  *CORE::GLOBAL::rename = sub {
    if (++$calls == 2) {
      open my $mark, ">", "$ENV{HELD}.held" or die;
      for (1 .. 300) { last if -e "$ENV{HELD}.go"; select undef, undef, undef, 0.1 }
    }
    return CORE::rename($_[0], $_[1]);
  };
}
1;
EOF
  rm "$PAGE" "$VERSION_FILE"
  HELD="$PWD" PERL5LIB="$PWD.lib" PERL5OPT=-MHeld bash "$BOARD" --html --no-open >/dev/null & p=$!
  for ((i = 0; i < 300; i++)); do [ -e "$PWD.held" ] && break; sleep 0.1; done
  held="$(page_version)"
  bash "$BOARD" --html --no-open >/dev/null
  : > "$PWD.go"; wait "$p"
  if [ ! -e "$PWD.held" ] || [ -z "$held" ] || [ "$held" = "$(page_version)" ]; then fail "$1" "the second run didn't overtake the first"
  elif [ "$(latest_version)" != "$(page_version)" ]; then fail "$1" "page $(page_version), version file $(latest_version)"
  elif [ "$(page_files)" != "$PAGE_FILES" ]; then fail "$1" "left behind: $(page_files)"
  else pass "$1"; fi
}
t_version() {   # the page's version, the version file and the one-step replacement
  new_repo version; ticket .scratch/a 01 ready-for-agent; commit
  queue c_versions_differ "version: two writes in one second differ, and the version file matches the page"
  bash "$BOARD" --html >/dev/null   # the page the next cases start from
  queue c_write_fails "version: a write that fails on the page leaves the old page and version file, and nothing else" 1
  queue c_write_fails "version: so does one that fails on the version file" 2
  queue c_write_fails "version: so does one that can't replace the page" rename
  queue c_two_at_once "version: two runs at once both succeed and leave one whole page and its version"
  queue c_overtaken "version: a run overtaken by another leaves the version of the page that is there"
}

# The command each Feature's frontier ticket is started with, as `<feature>: <command>; ...`.
next_commands() {
  bash "$BOARD" --html --no-open >/dev/null 2>&1
  raw_page_data | perl -MJSON::PP -0777 -ne 'print join("", map { "$_->{name}: " . ($_->{next} // "none") . "; " } @{ JSON::PP->new->utf8->decode($_)->{features} })'
}
c_next() {   # c_next <name> <expected>
  local got; got="$(next_commands)"
  if [ "$got" = "$2" ]; then pass "$1"; else fail "$1" "$got"; fi
}
t_next() {   # the Up next command
  new_repo next
  ticket .scratch/both 01 ready-for-agent; printf '# S\n' > .scratch/both/spec.md; printf '# M\n' > .scratch/both/map.md
  ticket .scratch/charted 01 resolved; ticket .scratch/charted 02 ""; printf '# M\n' > .scratch/charted/map.md
  ticket .scratch/loose 01 claimed; ticket .scratch/loose 02 ready-for-agent
  ticket .scratch/specced 01 ready-for-agent 02; ticket .scratch/specced 02 ready-for-agent; printf '# S\n' > .scratch/specced/spec.md
  ticket .scratch/stuck 01 needs-info; printf '# M\n' > .scratch/stuck/map.md
  queue c_next "next: a map with no Spec is worked with /wayfinder, everything else with /implement" \
    "both: /implement .scratch/both/issues/01-t.md; charted: /wayfinder .scratch/charted/map.md; loose: /implement .scratch/loose/issues/02-t.md; specced: /implement .scratch/specced/issues/02-t.md; stuck: none; "
}

# Each ticket's ticked and all checkbox lines, as `<number>=<ticked>/<all>` (`-` for none).
c_criteria() {   # c_criteria <name> <expected>
  local got
  bash "$BOARD" --html --no-open >/dev/null 2>&1
  got="$(raw_page_data | perl -MJSON::PP -0777 -ne 'print join(" ", map { "$_->{number}=" . ($_->{criteria} ? join("/", @{ $_->{criteria} }) : "-") } @{ JSON::PP->new->utf8->decode($_)->{tickets} })')"
  if [ "$got" = "$2" ]; then pass "$1"; else fail "$1" "$got"; fi
}
c_generated_time() {
  local got before after
  before="$(date -u +%s)"; bash "$BOARD" --html --no-open >/dev/null 2>&1; after="$(date -u +%s)"
  got="$(raw_page_data | perl -MJSON::PP -0777 -ne 'print JSON::PP->new->utf8->decode($_)->{generated} // "none"')"
  if [[ "$got" =~ ^[0-9]+$ ]] && [ "$got" -ge "$before" ] && [ "$got" -le "$after" ]; then pass "$1"
  else fail "$1" "generated '$got', run between $before and $after"; fi
}
t_criteria() {   # criteria progress, and the time the page was made
  new_repo criteria; mkdir -p .scratch/a/issues
  printf '# 01\n\n- [ ] a\n- [x] b\n  - [ ] nested\n\t- [x] tabbed\n* [X] capital\n+ [ ] plus\n1. [x] numbered\n- [ ]\n' > .scratch/a/issues/01-t.md
  printf '# 02\r\n\r\n- [x] a\r\n- [ ] b\r\n```\r\n- [ ] fenced\r\n```\r\n  ~~~~md\r\n- [x] fenced\r\n```\r\n- [x] still fenced\r\n  ~~~~\r\n- [x] after\r\n' > .scratch/a/issues/02-t.md
  printf '# 03\n\n[ ] no marker\n- [] empty\n- [y] other\n- [x]no space\nSay - [ ] mid-line\n```\n- [ ] unclosed fence\n' > .scratch/a/issues/03-t.md
  printf '\xef\xbb\xbf- [x] first line after a byte order mark' > .scratch/a/issues/04-t.md
  # A line that starts with a code span of three backticks opens no fence; one on a list item does.
  printf '# 05\n\n```bash run.sh``` is the command.\n- [ ] after a span\n' > .scratch/a/issues/05-t.md
  printf '# 06\n\n- ```\n  - [x] fenced\n  ```\n1. ~~~ sh\n   ~~~\n- [ ] after both\n' > .scratch/a/issues/06-t.md
  queue c_criteria "criteria: ticked and all checkbox lines, none inside fenced code" "01=4/8 02=2/3 03=- 04=1/1 05=0/1 06=0/1"
  queue c_generated_time "criteria: the data says when the page was generated"
}

c_align() {   # c_align <name> <locale>: per feature, the distinct character offsets of the first `[` on its ticket rows
  local offsets
  offsets="$(LC_ALL=$2 bash "$BOARD" | tr -d '\r' | perl -CS -ne '
    if (/^(\S+)$/) { $f = $1; next }
    if (/^  \d/) { $o{$f}{index($_, "[")} = 1 }
    END { print join(" ", map { "$_:" . join(",", sort keys %{$o{$_}}) } sort keys %o), "\n" }')"
  if [[ "$offsets" =~ ^a:[0-9]+\ b:[0-9]+$ ]]; then pass "$1"; else fail "$1" "offsets by feature: $offsets"$'\n'"$(LC_ALL=$2 bash "$BOARD")"; fi
}
t_align() {   # markers line up whatever bytes a title holds, under any locale
  new_repo align
  # a: an ASCII title is longest; b: a title with non-ASCII characters is longest.
  ticket .scratch/a 01 ready-for-agent "" "Plain ASCII title, the longest one here"
  ticket .scratch/a 02 ready-for-agent "" $'Arrows \xe2\x86\x92 then \xe2\x86\x92 and \xe2\x86\x92'
  ticket .scratch/a 03 ready-for-agent "" $'Caf\xc3\xa9 \xe2\x80\x94 dash'
  ticket .scratch/b 01 ready-for-agent "" "Short"
  ticket .scratch/b 02 ready-for-agent "" $'\xe2\x86\x92 \xe2\x86\x92 \xe2\x86\x92 arrows lead the longest title, caf\xc3\xa9'
  local loc
  for loc in C C.UTF-8; do queue c_align "align: markers start in one column per feature (LC_ALL=$loc)" "$loc"; done
}

# `open-page` cases. The board is run with fd 3 on the captured pipe: an opener left in
# the background inherits it, so the substitution returns only once the stub has
# finished and its log is complete.
opened() {   # opened [board-args...]: the board's output and exit code; the opened files, one per line, in $log
  log="$PWD.opened"; : > "$log"
  out="$(OPEN_LOG="$log" bash "$BOARD" "$@" 3>&1 2>&1; echo "exit $?")"; out="${out//$'\r'/}"
  mapfile -t opened_files < "$log"
}
# True when the run exited 0 and its last line is the page's path, with the page there.
page_last() {
  local -a l=(); mapfile -t l <<< "$out"
  [ "${l[-1]}" = "exit 0" ] && [[ "${l[-2]}" == "Page: "*/.scratch/.status/index.html ]] && [ -f "$PAGE" ]
}
c_open_once() {
  opened --html
  local f="${opened_files[0]-}"
  if ! page_last; then fail "$1" "got:"$'\n'"$out"
  elif [ "${#opened_files[@]}" != 1 ]; then fail "$1" "opener runs: ${#opened_files[@]}"
  elif ! [ "$f" -ef "$PAGE" ]; then fail "$1" "opened '$f', not the page"
  elif [[ "$OSTYPE" == @(msys|cygwin)* && "$f" == */* ]]; then fail "$1" "'$f' is not a Windows path"
  else pass "$1"; fi
}
c_no_open() {
  opened --html --no-open
  if ! page_last; then fail "$1" "got:"$'\n'"$out"
  elif [ "${#opened_files[@]}" != 0 ]; then fail "$1" "opened ${opened_files[*]}"
  else pass "$1"; fi
}
c_no_open_alone() {
  local plain
  opened; plain="$out"
  opened --no-open
  if [ "$out" != "$plain" ]; then fail "$1" "got:"$'\n'"$out"
  elif [ "${#opened_files[@]}" != 0 ] || [ -e "$PAGE" ]; then fail "$1" "a page was written or opened"
  else pass "$1"; fi
}
c_open_fails() {
  local ran="$PWD.failed"
  openers "$PWD.failing" ": > '$ran'; echo 'opener noise'; echo 'opener noise' >&2; exit 1"
  PATH="$PWD.failing:$PATH" opened --html
  if [ ! -e "$ran" ]; then fail "$1" "the failing opener never ran"
  elif page_last && [[ "$out" != *noise* ]]; then pass "$1"; else fail "$1" "got:"$'\n'"$out"; fi
}
c_open_missing() {   # PATH holds only what the board itself starts
  local bin="$PWD.bare" c real
  mkdir "$bin"
  for c in date mkdir perl; do
    real="$(type -P "$c")"
    printf '#!%s\nexec %q "$@"\n' "$BASH" "$real" > "$bin/$c"
  done
  chmod +x "$bin"/*
  for c in "${OPENER_NAMES[@]}"; do
    [ -z "$(PATH="$bin" type -P "$c")" ] || { fail "$1" "$c is still on PATH"; return; }
  done
  out="$(PATH="$bin" "$BASH" "$BOARD" --html 3>&1 2>&1; echo "exit $?")"; out="${out//$'\r'/}"
  if page_last && [[ "$out" != *"not found"* ]]; then pass "$1"; else fail "$1" "got:"$'\n'"$out"; fi
}
c_open_unknown() {
  opened --html nope
  if [[ "$out" != *"No feature named 'nope'"* ]]; then fail "$1" "no unknown-feature message in:"$'\n'"$out"
  elif [ "${#opened_files[@]}" != 0 ] || [ -e "$PAGE" ]; then fail "$1" "a page was written or opened"
  else pass "$1"; fi
}
# The stub stays up until the case says so, or for about 20 s: a board that waited
# for it would return only after the stub had ended.
c_open_no_wait() {
  local release="$PWD.release" ended="$PWD.ended" i
  openers "$PWD.slow" "cd /; for ((i = 0; i < 100; i++)); do [ -e '$release' ] && break; sleep 0.2; done; : > '$ended'"
  out="$(PATH="$PWD.slow:$PATH" bash "$BOARD" --html 2>&1; echo "exit $?")"; out="${out//$'\r'/}"
  local waited=no; [ ! -e "$ended" ] || waited=yes
  : > "$release"
  for ((i = 0; i < 100; i++)); do [ -e "$ended" ] && break; sleep 0.1; done
  if [ "$waited" = yes ]; then fail "$1" "the board waited for the opener to end"
  elif ! page_last; then fail "$1" "got:"$'\n'"$out"
  elif [ ! -e "$ended" ]; then fail "$1" "the opener never ran"
  else pass "$1"; fi
}
t_open-page() {   # --html opens the page it wrote
  new_repo open-page; ticket .scratch/a 01 ready-for-agent; commit
  queue c_open_once "open-page: --html runs the opener once, with the page"
  queue c_no_open "open-page: --no-open writes the page and runs no opener"
  queue c_no_open_alone "open-page: --no-open without --html changes nothing"
  queue c_open_fails "open-page: a failing opener is not a failure, and prints nothing"
  queue c_open_missing "open-page: no opener at all is not a failure"
  queue c_open_unknown "open-page: an unknown feature writes and opens nothing"
  queue c_open_no_wait "open-page: the run doesn't wait for the opener"
  new_repo "open page, spaced"; ticket .scratch/a 01 ready-for-agent; commit
  queue c_open_once "open-page: a repo path with a space and a comma gives the opener the page"
}

c_read_only() {
  local before after
  before="$(git rev-parse HEAD) $(git status --porcelain --ignored | tr '\n' ' ')"
  board >/dev/null
  after="$(git rev-parse HEAD) $(git status --porcelain --ignored | tr '\n' ' ')"
  if [ "$before" = "$after" ] && [ -z "$(git status --porcelain --ignored)" ]; then pass "$1"
  else fail "$1" "before '$before', after '$after'"; fi
}
t_read-only() {
  new_repo read-only
  ticket .scratch/a 01 ready-for-agent; ticket .scratch/a 02 resolved; commit
  queue c_read_only "read-only: no ticket file or git state changes"
}

c_readme() {
  local sample got
  sample="$(tr -d '\r' < "$ROOT/README.md" | sed -n '/^## The ticket board$/,/^## /p' | sed -n '/^```$/,/^```$/p' | sed '1d;$d')"
  got="$(bash "$BOARD" login-hardening | tr -d '\r')"
  if [ -n "$sample" ] && [ "$sample" = "$got" ]; then pass "$1"
  else fail "$1" "README has:"$'\n'"$sample"$'\n'"board prints:"$'\n'"$got"; fi
}
t_readme() {   # the sample board in the README is what the board prints, padding included
  new_repo readme
  local d=.scratch/login-hardening
  ticket $d 01 resolved "" "Count failed sign-ins"; ticket $d 02 resolved "" "Store the lock"
  ticket $d 03 ready-for-agent "" "Lock after repeated failures"; ticket $d 04 ready-for-agent 03 "Unlock by email"
  ticket $d 05 needs-triage "" "Audit lockouts"
  queue c_readme "readme: the sample board matches the board's output"
}

c_from_subfolder() {   # run from a Component's subfolder: the whole repo, and the page at the root
  local out; out="$(cd app/src && bash "$BOARD" --html --no-open 2>&1 | tr -d '\r' | tr -s ' ')"
  if [ "$(printf '%s\n' "$out" | head -1)" = "Tickets: 4 open, 1 closed" ] && printf '%s\n' "$out" | grep -qx 'alpha' \
    && printf '%s\n' "$out" | grep -qx "Page: $(pwd -W 2>/dev/null || pwd)/.scratch/.status/index.html" \
    && [ -f "$PAGE" ] && [ ! -e app/src/.scratch ] && [ ! -e app/.scratch/.status ]; then pass "$1"
  else fail "$1" "got:"$'\n'"$out"; fi
}
c_component_data() {   # c_component_data <name> <expected>: per Feature its name, path and next command; per ticket its Feature
  bash "$BOARD" --html --no-open >/dev/null 2>&1
  local got; got="$(raw_page_data | perl -MJSON::PP -0777 -ne '
    my $d = JSON::PP->new->utf8->decode($_);
    print join("; ", map { "$_->{name} $_->{path} " . ($_->{next} // "-") } @{ $d->{features} }), " | ",
      join("; ", map { "$_->{feature} $_->{path}" } @{ $d->{tickets} })')"
  if [ "$got" = "$2" ]; then pass "$1"; else fail "$1" "got:"$'\n'"$got"$'\n'"expected:"$'\n'"$2"; fi
}
t_components() {   # a monorepo: each subfolder with its own .scratch/ or docs/requirements/ is a Component
  new_repo components
  ticket .scratch/alpha 01 ready-for-agent "" "Root alpha"
  ticket app/.scratch/alpha 01 ready-for-agent "" "App alpha"; ticket app/.scratch/gamma 01 resolved "" "App gamma"
  ticket app/sub/.scratch/beta 01 ready-for-agent "" "Sub beta"; ticket app-x/.scratch/zeta 01 ready-for-agent "" "Dash zeta"
  mkdir -p app/src lib/docs/requirements; echo '# Requirements' > lib/docs/requirements/README.md; : > app/src/main.sh
  # Copies of tickets the board must not read: an ignored folder, installed dependencies (not
  # ignored), a nested repo and a worktree.
  ticket ignored/.scratch/copy 01 ready-for-agent "" "Ignored copy"; echo 'ignored/' > .gitignore
  ticket node_modules/pkg/.scratch/copy 01 ready-for-agent "" "Dependency copy"
  commit
  git worktree add -q -b other "$r/tree"
  mkdir nested && git -C nested init -q && ticket nested/.scratch/copy 01 ready-for-agent "" "Nested copy"
  order "components: root Features first, then each Component's, named <component>/<feature>, a nested one straight after its own" \
    'alpha' ' 01 Root alpha .*' 'app/alpha' ' 01 App alpha .*' 'app/gamma' 'app/sub/beta' ' 01 Sub beta .*' 'app-x/zeta'
  first_line "components: the summary counts every Component's tickets" "Tickets: 4 open, 1 closed"
  lacks "components: an ignored folder, dependencies, a nested repo and a worktree are not read" 'copy|Copy|^tree|^other'
  lacks "components: a Component with Requirements and no .scratch/ adds no Feature" '^lib'
  args=(app)
  order "components: a Component names all its own Features" 'app/alpha' 'app/gamma'
  lacks "components: naming a Component leaves out the root and the Components inside it" '^alpha|Root alpha|Sub beta'
  args=(app/alpha)
  has   "components: <component>/<feature> names one Feature" ' 01 App alpha .*'
  lacks "components: <component>/<feature> leaves out the same name elsewhere" 'Root alpha'
  args=(alpha)
  order "components: a bare name names that Feature at the root and in every Component" 'alpha' ' 01 Root alpha .*' 'app/alpha' ' 01 App alpha .*'
  first_line "components: the summary counts the Features named" "Tickets: 2 open, 0 closed"
  args=(app/sub/beta)
  has   "components: a nested Component's Feature can be named" ' 01 Sub beta .*'
  exact "components: a Component with no .scratch/ can be named" "No tickets under lib/.scratch/."$'\n'"exit 0" lib
  exact "components: an unknown name lists the Features and the Components" \
    "No feature named 'nope' under .scratch/. Known features: alpha, app/alpha, app/gamma, app/sub/beta, app-x/zeta. Known components: app, app/sub, app-x, lib."$'\n'"exit 1" nope
  exact "components: a Feature named with a Component it isn't in is unknown" \
    "No feature named 'lib/alpha' under .scratch/. Known features: alpha, app/alpha, app/gamma, app/sub/beta, app-x/zeta. Known components: app, app/sub, app-x, lib."$'\n'"exit 1" lib/alpha
  queue c_from_subfolder "components: run from a subfolder, the board shows the whole repo and writes the page at the root"
  queue c_component_data "components: the page's data names each Feature by Component, and each Up next command by its path from the root" \
    "alpha .scratch/alpha /implement .scratch/alpha/issues/01-t.md; app/alpha app/.scratch/alpha /implement app/.scratch/alpha/issues/01-t.md; app/gamma app/.scratch/gamma -; app/sub/beta app/sub/.scratch/beta /implement app/sub/.scratch/beta/issues/01-t.md; app-x/zeta app-x/.scratch/zeta /implement app-x/.scratch/zeta/issues/01-t.md | alpha .scratch/alpha/issues/01-t.md; app/alpha app/.scratch/alpha/issues/01-t.md; app/gamma app/.scratch/gamma/issues/01-t.md; app/sub/beta app/sub/.scratch/beta/issues/01-t.md; app-x/zeta app-x/.scratch/zeta/issues/01-t.md"
  queue c_start_on "components: a name that picks one Feature starts the page there, and a Component starts it on the board" \
    app/alpha:app/alpha app/sub/beta:app/sub/beta app:null alpha:null lib:null
  # Committed and uncommitted tickets are both read, and a Spec or map alone makes a Feature.
  new_repo components-kinds
  mkdir -p web/.scratch/planned web/.scratch/charted web/.scratch/notes
  echo '# Spec' > web/.scratch/planned/spec.md; echo '# Map' > web/.scratch/charted/map.md; echo '# Notes' > web/.scratch/notes/notes.md
  commit; ticket web/.scratch/fresh 01 ready-for-agent "" "Not yet committed"
  order "components: a Spec or map alone is a Component's Feature, and an uncommitted ticket is read" \
    'web/charted' ' \(map, no tickets yet\)' 'web/fresh' ' 01 Not yet committed .*' 'web/planned' ' \(spec, no tickets yet\)'
  lacks "components: a directory with no tickets, Spec or map is not a Feature" '^web/notes'
}
c_start_on() {   # c_start_on <name> <argument:expected start>...
  local name="$1" pair got all=""; shift
  for pair; do
    bash "$BOARD" --html --no-open "${pair%%:*}" >/dev/null 2>&1
    got="$(raw_page_data | perl -MJSON::PP -0777 -ne 'print JSON::PP->new->utf8->decode($_)->{start} // "null"')"
    all+="${all:+ }${pair%%:*}:$got"
  done
  if [ "$all" = "$*" ]; then pass "$name"; else fail "$name" "got $all"; fi
}

for s in empty open order blocked blockers frontier notes fields summary all feature kinds align read-only readme html version open-page next criteria components; do
  section "$s" && "t_$s"
done
if [ "$ran" = 0 ]; then echo "no case matches any of: ${FILTERS[*]-}"; exit 1; fi
if [ "$JOBS" -gt 1 ]; then
  wait
  for ((k = 1; k <= ran; k++)); do report "$k"; done
fi
[ "$failed" = 0 ] && echo "all passed ($ran cases)" || { echo "FAILED"; exit 1; }
