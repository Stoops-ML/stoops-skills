#!/usr/bin/env bash
# Ticket parsing for the ticket board: a ticket's status, blockers and the
# frontier. Source it; it defines functions and the arrays below, and runs
# nothing. Paths are as given, from the current directory; a blocker written as a
# path is read from the repo root, so a caller that asks about blockers is there.
#
# Each file is read once, with bash builtins only, and cached by path in:
#   TK_STATUS[f] TK_TYPE[f]  first word of the file's `Status:` / `Type:` line
#   TK_BLOCKERS[f]           the entries of its `Blocked by:` line, newline-separated
#   TK_TITLE[f]              its first `# ` heading, without a number prefix (`02: `, `02 - `)
#   TK_NUM[f]                its number as written (`08`) when it is a ticket, else empty
# The functions return results in the tk_* variables they name, never on stdout, so
# callers need no $(...) subshell. These TK_* and tk_* names belong to this file; a name
# ending in `_` is internal to it.
# Process starts (and, on Git Bash, subshells) are slow, so nothing here starts one.

declare -gA TK_STATUS=() TK_TYPE=() TK_BLOCKERS=() TK_TITLE=() TK_NUM=() TK_FILE_NUM=() TK_OPEN_NUM=() TK_LOADED=()
declare -ga tk_tickets=() tk_blockers=() tk_blocker_states=()
declare -g tk_frontier="" tk_blockers_=""

# ticket_read <file>: parse a file into the TK_* arrays (once per path). A field is the first
# `<Name>:` line, with or without bold, and its value the first word after it. A CRLF line's
# `\r` is dropped first; the title and the blockers drop every other `\r` too. A file that is
# missing or not a regular file reads as all fields empty.
ticket_read() {
  local f="$1" line s v field status="" type="" blockers="" title="" got_status="" got_type="" got_blockers="" got_title=""
  local -a lines=()
  [ -n "${TK_STATUS[$f]+set}" ] && return 0
  [ -f "$f" ] && mapfile -t lines < "$f"
  for line in "${lines[@]+"${lines[@]}"}"; do
    line="${line%$'\r'}"
    if [ -z "$got_title" ] && [[ $line == '#'[[:space:]]* ]]; then
      got_title=1
      v="${line#\#}"; v="${v#"${v%%[![:space:]]*}"}"; v="${v//$'\r'/}"
      # A number prefix: digits, spaces, any of `:.)-`, spaces.
      if [[ $v == [0-9]* ]]; then
        v="${v#"${v%%[!0-9]*}"}"; v="${v#"${v%%[![:space:]]*}"}"
        v="${v#"${v%%[!-.:)]*}"}"; v="${v#"${v%%[![:space:]]*}"}"
      fi
      title="$v"
      continue
    fi
    [[ $line == *:* ]] || continue
    s="${line#"${line%%[!*]*}"}"   # the line without its leading bold
    case "$s" in
      Status:*) [ -z "$got_status" ] || continue; got_status=1; field=status; v="${s#Status:}" ;;
      Type:*) [ -z "$got_type" ] || continue; got_type=1; field=type; v="${s#Type:}" ;;
      'Blocked by:'*)
        [ -z "$got_blockers" ] || continue; got_blockers=1
        ticket_blockers_ "${s#Blocked by:}"; blockers="$tk_blockers_"
        continue ;;
      *) continue ;;
    esac
    v="${v#"${v%%[!*]*}"}"; v="${v#"${v%%[![:space:]]*}"}"; v="${v%%[[:space:]]*}"
    if [ "$field" = status ]; then status="$v"; else type="$v"; fi
  done
  TK_STATUS[$f]="$status"; TK_TYPE[$f]="$type"; TK_BLOCKERS[$f]="$blockers"; TK_TITLE[$f]="$title"
  # A ticket is a file whose name starts with its number; other files in issues/ are not tickets.
  s="${f##*/}"
  if [ -f "$f" ] && [[ $s == [0-9]* ]]; then TK_NUM[$f]="${s%%[!0-9]*}"; else TK_NUM[$f]=""; fi
}

# ticket_blockers_ <text after `Blocked by:`>: its entries, newline-separated in tk_blockers_.
# Text in parentheses is ignored; the rest is split at commas, and each part is an entry,
# without the bold, backticks and closing full stop around it. A part that says `none`
# (with no number or path) is not an entry.
ticket_blockers_() {
  local s="${1//$'\r'/}" e was
  local paren='\([^()]*\)'
  local -a parts=()
  tk_blockers_=""
  s="${s//$'\t'/ }"
  while [[ $s =~ $paren ]]; do s="${s/"${BASH_REMATCH[0]}"/ }"; done   # innermost first
  IFS=, read -r -a parts <<< "$s"
  for e in "${parts[@]+"${parts[@]}"}"; do
    was=""
    while [ "$e" != "$was" ]; do
      was="$e"
      e="${e#"${e%%[![:space:]\*\`]*}"}"; e="${e%"${e##*[![:space:]\*\`.]}"}"
    done
    [ -n "$e" ] || continue
    if [[ $e == [Nn][Oo][Nn][Ee] || $e == [Nn][Oo][Nn][Ee][![:alnum:]]* ]] && [[ $e != *[0-9/]* ]]; then continue; fi
    tk_blockers_+="${tk_blockers_:+$'\n'}$e"
  done
}

# ticket_is_open <file>: true unless its status is resolved or wontfix.
ticket_is_open() {
  ticket_read "$1"
  case "${TK_STATUS[$1]}" in resolved|wontfix) return 1 ;; *) return 0 ;; esac
}

# tickets_load <dir>: read every regular *.md file of an issues directory. Sets tk_tickets to
# the tickets among them, in glob order, and indexes the open tickets'
# numbers (as decimal: `08` = `8`) for ticket_open_blockers.
tickets_load() {
  local d="$1" f n
  tk_tickets=()
  for f in "$d"/*.md; do
    [ -f "$f" ] || continue
    ticket_read "$f"
    n="${TK_NUM[$f]}"
    [ -n "$n" ] || continue
    tk_tickets+=("$f")
    [ -n "${TK_FILE_NUM[$d/$((10#$n))]+set}" ] || TK_FILE_NUM[$d/$((10#$n))]="$f"
    ticket_is_open "$f" && TK_OPEN_NUM[$d/$((10#$n))]=1
  done
  TK_LOADED[$d]=1
}

# ticket_blockers <file>: a ticket's blockers, in line order, in two arrays. An entry is a bare
# number (a ticket in the same directory) or a ticket file's path from the repo root.
#   tk_blockers[i]        for a ticket in the same directory, its number (as written, when the
#                         entry is one); for any other, its path; the entry itself when broken
#   tk_blocker_states[i]  open, closed (resolved or wontfix), or broken: it names no ticket
# A ticket is blocked when any state is not closed. Loads the ticket's directory first
# (resetting tk_tickets) unless tickets_load already has.
ticket_blockers() {
  local f="$1" d b n ref state
  # <anything>/.scratch/<feature>/issues/<nn>….md, from the root: not absolute, no `.` or `..`.
  local path='^([^/]+/)*\.scratch/[^/]+/issues/[0-9][^/]*\.md$' dots='(^|/)\.\.?/'
  local -a entries=()
  d="${f%/*}"; [ "$d" != "$f" ] || d=.
  ticket_read "$f"
  tk_blockers=(); tk_blocker_states=()
  [ -n "${TK_BLOCKERS[$f]}" ] || return 0
  [ -n "${TK_LOADED[$d]+set}" ] || tickets_load "$d"
  mapfile -t entries <<< "${TK_BLOCKERS[$f]}"
  for b in "${entries[@]}"; do
    ref="$b"; state=broken
    if [[ $b != *[!0-9]* ]]; then
      n="$d/$((10#$b))"
      if [ -n "${TK_FILE_NUM[$n]+set}" ]; then
        if [ -n "${TK_OPEN_NUM[$n]+set}" ]; then state=open; else state=closed; fi
      fi
    elif [[ $b =~ $path && ! $b =~ $dots && $b != ?:* ]] && [ -f "$b" ]; then
      if ticket_is_open "$b"; then state=open; else state=closed; fi
      [ "${b%/*}" != "$d" ] || ref="${TK_NUM[$b]}"
    fi
    tk_blockers+=("$ref"); tk_blocker_states+=("$state")
  done
}

# tickets_frontier <dir>: the first frontier ticket of an issues directory, in glob order, in
# tk_frontier (empty when there is none): Status is ready-for-agent or carries no triage role
# (a /to-tickets ticket); not resolved, wontfix, claimed, needs-triage, needs-info or
# ready-for-human; every blocker resolved. Leaves tk_tickets as tickets_load sets it.
tickets_frontier() {
  local f s
  tk_frontier=""
  tickets_load "$1"
  for f in "${tk_tickets[@]+"${tk_tickets[@]}"}"; do
    case "${TK_STATUS[$f]}" in resolved|wontfix|claimed|needs-triage|needs-info|ready-for-human) continue ;; esac
    ticket_blockers "$f"
    for s in "${tk_blocker_states[@]+"${tk_blocker_states[@]}"}"; do [ "$s" = closed ] || continue 2; done
    tk_frontier="$f"; return 0
  done
}
