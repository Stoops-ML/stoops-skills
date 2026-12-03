#!/usr/bin/env bash
# Tests skills/ticket-board/board.sh at its command line: builds small scratch
# repos, one per fact, runs the board from the repo root and checks the lines it
# prints. Whitespace is squeezed before matching, so column padding doesn't
# matter. The skill's prompt is tried by hand (see docs/agents/workflow.md).
#   bash tests/ticket-board.test.sh [filter ...]
# A filter is a section name (`blocked`) or the start of a case name
# (`blocked: names`); only the matching sections build their repos and run. The
# sections are listed at the bottom of this file.

set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BOARD="$ROOT/skills/ticket-board/board.sh"
FACTS="$ROOT/skills/whats-next/facts.sh"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
failed=0 ran=0
FILTERS=("$@")

new_repo() {   # new_repo <name>
  r="$tmp/$1"; mkdir -p "$r"; cd "$r" || exit 1
  git init -q -b main; git config core.autocrlf false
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
# want <name>: true when the case runs (no filter, or its name starts with one); counts it.
want() {
  local p
  [ "${#FILTERS[@]}" = 0 ] && { ran=$((ran + 1)); return 0; }
  for p in "${FILTERS[@]}"; do [[ "$1" == "$p"* ]] && { ran=$((ran + 1)); return 0; }; done
  return 1
}
args=()   # arguments for the board, set by a section before its cases
board() { bash "$BOARD" "${args[@]+"${args[@]}"}" | tr -d '\r' | tr -s ' '; }
pass() { echo "ok   - $1"; }
fail() { echo "FAIL - $1: $2"; failed=1; }
has() {   # has <name> <line-regex>: some printed line matches the whole regex
  want "$1" || return 0
  out="$(board)"
  if printf '%s\n' "$out" | grep -Eqx "$2"; then pass "$1"; else fail "$1" "no line matching '$2' in:"$'\n'"$out"; fi
}
lacks() {   # lacks <name> <regex>: no printed line contains the regex
  want "$1" || return 0
  out="$(board)"
  if printf '%s\n' "$out" | grep -Eq "$2"; then fail "$1" "unexpected '$2' in:"$'\n'"$out"; else pass "$1"; fi
}
order() {   # order <name> <regex>...: the first lines matching each regex appear in this order
  want "$1" || return 0
  out="$(board)"; local name="$1" prev=0 n re; shift
  for re in "$@"; do
    n="$(printf '%s\n' "$out" | grep -Enx "$re" | head -1 | cut -d: -f1)"
    if [ -z "$n" ] || [ "$n" -le "$prev" ]; then fail "$name" "'$re' out of order in:"$'\n'"$out"; return; fi
    prev="$n"
  done
  pass "$name"
}
first_line() {   # first_line <name> <expected first line>
  want "$1" || return 0
  out="$(board)"
  if [ "$(printf '%s\n' "$out" | head -1)" = "$2" ]; then pass "$1"; else fail "$1" "got:"$'\n'"$out"; fi
}
# The board's frontier tickets, as feature/number, against facts.sh's `frontier` line.
same_frontier() {   # same_frontier <name>
  want "$1" || return 0
  local expected got
  expected="$(bash "$FACTS" | tr -d '\r' | sed -n 's/^frontier=//p' | tr ' ' '\n' | grep -v '^none$' \
    | sed 's|^\.scratch/\([^/]*\)/issues/\([0-9]*\).*|\1/\2|' | sort)"
  got="$(board | awk '/^[^ ]/ { feat=$0 } /^ [0-9]+ .*\[frontier\]$/ { print feat "/" $1 }' | sort)"
  if [ -n "$expected" ] && [ "$expected" = "$got" ]; then pass "$1"; else fail "$1" "board '$got', facts '$expected'"; fi
}

t_empty() {
  new_repo empty
  if want "empty: one-line message"; then
    out="$(board)"
    if [ "$out" = "No tickets under .scratch/." ]; then pass "empty: one-line message"; else fail "empty: one-line message" "got:"$'\n'"$out"; fi
  fi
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

t_frontier() {
  new_repo frontier
  ticket .scratch/a 01 resolved; ticket .scratch/a 02 claimed; ticket .scratch/a 03 ready-for-agent "02"; ticket .scratch/a 04 ready-for-agent
  ticket .scratch/b 01 needs-triage; ticket .scratch/b 02 open
  same_frontier "frontier: markers match facts.sh across features"
  has   "frontier: the first unblocked ready ticket is marked" ' 04 Ticket 04 \[ready-for-agent\] \[free\] \[frontier\]'
  has   "frontier: a blocked ticket is not marked" ' 03 Ticket 03 \[ready-for-agent\] \[blocked by 02\]'
  has   "frontier: a free claimed ticket is not marked" ' 02 Ticket 02 \[claimed\] \[free\]'
  ticket .scratch/a 02 resolved
  same_frontier "frontier: moves when a blocker resolves, still matching facts.sh"
}

t_notes() {   # files in issues/ that are not tickets
  new_repo notes; mkdir -p .scratch/f/issues
  printf '# 01: Waits\n\nBlocked by: 02\n\nStatus: ready-for-agent\n' > .scratch/f/issues/01-a.md
  printf '# 02: Asks\n\nStatus: needs-info\n' > .scratch/f/issues/02-b.md
  printf '# Notes\n\nStatus: ready-for-agent\n' > .scratch/f/issues/notes.md
  if want "notes: an unnumbered file is not a ticket"; then
    out="$(bash "$BOARD" 2>&1 | tr -d '\r' | tr -s ' ')"
    if [ "$(printf '%s\n' "$out" | head -1)" = "Tickets: 2 open, 0 closed" ] && ! printf '%s\n' "$out" | grep -q 'Notes\|error'; then
      pass "notes: an unnumbered file is not a ticket"; else fail "notes: an unnumbered file is not a ticket" "got:"$'\n'"$out"; fi
  fi
  if want "notes: facts.sh finds no frontier"; then
    f="$(bash "$FACTS" 2>&1 | tr -d '\r' | grep -E '^frontier=|error')"
    if [ "$f" = "frontier=none" ]; then pass "notes: facts.sh finds no frontier"; else fail "notes: facts.sh finds no frontier" "got '$f'"; fi
  fi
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
  args=()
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
  if want "feature: an unknown name lists the known features"; then
    out="$(bash "$BOARD" gamma 2>&1 | tr -d '\r')"
    code="$(bash "$BOARD" gamma >/dev/null 2>&1; echo $?)"
    if [ "$code" != 0 ] && [ "$out" = "No feature named 'gamma' under .scratch/. Known features: alpha, beta." ]; then
      pass "feature: an unknown name lists the known features"
    else fail "feature: an unknown name lists the known features" "exit $code, got:"$'\n'"$out"; fi
  fi
  if want "feature: an unknown option or a second name prints the usage"; then
    out="$(bash "$BOARD" --open 2>&1; echo "exit $?"; bash "$BOARD" alpha beta 2>&1; echo "exit $?")"
    if [ "$(printf '%s\n' "$out" | tr -d '\r')" = "Usage: board.sh [--all] [feature]"$'\n'"exit 2"$'\n'"Usage: board.sh [--all] [feature]"$'\n'"exit 2" ]; then
      pass "feature: an unknown option or a second name prints the usage"
    else fail "feature: an unknown option or a second name prints the usage" "got:"$'\n'"$out"; fi
  fi
  args=()
}

t_kinds() {   # features charted with a map, and Specs with no tickets
  new_repo kinds
  mkdir -p .scratch/mapped .scratch/planned .scratch/charted
  echo '# Map' > .scratch/mapped/map.md
  ticket .scratch/mapped 01 resolved "" "Asked"; ticket .scratch/mapped 02 ready-for-agent "01" "Answer next"
  echo '# Spec' > .scratch/planned/spec.md
  echo '# Map' > .scratch/charted/map.md
  order "kinds: a feature with a map is listed with its tickets" 'mapped' ' 02 Answer next \[ready-for-agent\] \[free\] \[frontier\]'
  if want "kinds: the map's frontier matches facts.sh"; then
    f="$(bash "$FACTS" | tr -d '\r' | sed -n 's/^maps_frontier=//p')"
    if [ "$f" = "mapped: .scratch/mapped/issues/02-t.md" ]; then pass "kinds: the map's frontier matches facts.sh"
    else fail "kinds: the map's frontier matches facts.sh" "facts says '$f'"; fi
  fi
  order "kinds: a Spec with no tickets is listed with a note" 'planned' ' \(spec, no tickets yet\)'
  order "kinds: a map with no tickets is listed with a note" 'charted' ' \(map, no tickets yet\)'
  first_line "kinds: the summary counts only tickets" "Tickets: 1 open, 1 closed"
  args=(planned)
  order "kinds: a Spec with no tickets can be named" 'No tickets under .scratch/planned/.' 'planned' ' \(spec, no tickets yet\)'
  args=()
  if want "kinds: an unknown name lists every kind of feature"; then
    out="$(bash "$BOARD" gamma 2>&1 | tr -d '\r')"
    if [ "$out" = "No feature named 'gamma' under .scratch/. Known features: charted, mapped, planned." ]; then
      pass "kinds: an unknown name lists every kind of feature"; else fail "kinds: an unknown name lists every kind of feature" "got:"$'\n'"$out"; fi
  fi
}

t_read-only() {
  new_repo read-only
  ticket .scratch/a 01 ready-for-agent; ticket .scratch/a 02 resolved; commit
  want "read-only: no ticket file or git state changes" || return 0
  local before after
  before="$(git rev-parse HEAD) $(git status --porcelain --ignored | tr '\n' ' ')"
  board >/dev/null
  after="$(git rev-parse HEAD) $(git status --porcelain --ignored | tr '\n' ' ')"
  if [ "$before" = "$after" ] && [ -z "$(git status --porcelain --ignored)" ]; then pass "read-only: no ticket file or git state changes"
  else fail "read-only: no ticket file or git state changes" "before '$before', after '$after'"; fi
}

for s in empty open order blocked frontier notes fields summary all feature kinds read-only; do
  section "$s" && "t_$s"
done
if [ "$ran" = 0 ]; then echo "no case matches any of: ${FILTERS[*]-}"; exit 1; fi
[ "$failed" = 0 ] && echo "all passed ($ran cases)" || { echo "FAILED"; exit 1; }
