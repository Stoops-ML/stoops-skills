#!/usr/bin/env bash
# Ticket parsing shared by skills/whats-next/facts.sh and the ticket board, so
# the two never disagree about a ticket's status, blockers or the frontier.
# Source it; it defines functions and the arrays below, and runs nothing. Paths
# are as given, from the current directory.
#
# Each file is read once, with bash builtins only, and cached by path in:
#   TK_STATUS[f] TK_TYPE[f]  first word of the file's `Status:` / `Type:` line
#   TK_BLOCKERS[f]           numbers on its `Blocked by:` line, as written, space-separated
#   TK_TITLE[f]              its first `# ` heading, without a number prefix (`02: `, `02 - `)
#   TK_NUM[f]                its number as written (`08`) when it is a ticket, else empty
# The functions return results in the tk_* variables they name, never on stdout, so
# callers need no $(...) subshell. These TK_* and tk_* names belong to this file; a name
# ending in `_` is internal to it.
# Process starts (and, on Git Bash, subshells) are slow, so nothing here starts one.

declare -gA TK_STATUS=() TK_TYPE=() TK_BLOCKERS=() TK_TITLE=() TK_NUM=() TK_OPEN_NUM=() TK_LOADED=()
declare -ga tk_files=() tk_tickets=() tk_open_blockers=()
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

# ticket_blockers_ <text after `Blocked by:`>: the digit runs in it, text in parentheses
# ignored, space-separated in tk_blockers_.
ticket_blockers_() {
  local s="${1//$'\r'/}" rest="" d
  tk_blockers_=""
  # Drop each `(...)`: from a `(` to the first `)` after it.
  while [[ $s == *'('*')'* ]]; do
    d="${s#*\(}"; rest+="${s%%\(*}"; s="${d#*\)}"
  done
  s="$rest$s"
  while [[ $s == *[0-9]* ]]; do
    s="${s#"${s%%[0-9]*}"}"; d="${s%%[!0-9]*}"; s="${s#"$d"}"
    tk_blockers_+="${tk_blockers_:+ }$d"
  done
}

# ticket_is_open <file>: true unless its status is resolved or wontfix.
ticket_is_open() {
  ticket_read "$1"
  case "${TK_STATUS[$1]}" in resolved|wontfix) return 1 ;; *) return 0 ;; esac
}

# tickets_load <dir>: read every regular *.md file of an issues directory. Sets tk_files to them
# and tk_tickets to the tickets among them, both in glob order, and indexes the open tickets'
# numbers (as decimal: `08` = `8`) for ticket_open_blockers.
tickets_load() {
  local d="$1" f n
  tk_files=(); tk_tickets=()
  for f in "$d"/*.md; do
    [ -f "$f" ] || continue
    ticket_read "$f"; tk_files+=("$f")
    n="${TK_NUM[$f]}"
    [ -n "$n" ] || continue
    tk_tickets+=("$f")
    ticket_is_open "$f" && TK_OPEN_NUM[$d/$((10#$n))]=1
  done
  TK_LOADED[$d]=1
}

# ticket_open_blockers <file>: the blocker numbers of a ticket that are still open, as written on
# its `Blocked by:` line, in tk_open_blockers. A ticket is blocked when that is non-empty. A
# blocker with no ticket in the ticket's directory doesn't block. Loads that directory first
# (resetting tk_files and tk_tickets) unless tickets_load already has.
ticket_open_blockers() {
  local f="$1" d
  d="${f%/*}"; [ "$d" != "$f" ] || d=.
  ticket_read "$f"
  open_numbers_ "$d" "${TK_BLOCKERS[$f]}"
}

# tickets_open_among <dir> <text after `Blocked by:`>: the same, for a `Blocked by:` line that
# isn't a ticket's own: the numbers in the text that name an open ticket of <dir>.
tickets_open_among() {
  ticket_blockers_ "$2"
  open_numbers_ "$1" "$tk_blockers_"
}

# open_numbers_ <dir> <numbers>: those of an open ticket of <dir>, in tk_open_blockers.
open_numbers_() {
  local d="$1" b
  tk_open_blockers=()
  [ -n "${TK_LOADED[$d]+set}" ] || tickets_load "$d"
  for b in $2; do
    [ -n "${TK_OPEN_NUM[$d/$((10#$b))]+set}" ] && tk_open_blockers+=("$b")
  done
}

# tickets_frontier <dir>: the first frontier ticket of an issues directory, in glob order, in
# tk_frontier (empty when there is none): Status is ready-for-agent or carries no triage role
# (a /to-tickets ticket); not resolved, wontfix, claimed, needs-triage, needs-info or
# ready-for-human; every blocker resolved. Leaves tk_files and tk_tickets as tickets_load sets them.
tickets_frontier() {
  local f
  tk_frontier=""
  tickets_load "$1"
  for f in "${tk_tickets[@]+"${tk_tickets[@]}"}"; do
    case "${TK_STATUS[$f]}" in resolved|wontfix|claimed|needs-triage|needs-info|ready-for-human) continue ;; esac
    ticket_open_blockers "$f"
    [ "${#tk_open_blockers[@]}" = 0 ] && { tk_frontier="$f"; return 0; }
  done
}
