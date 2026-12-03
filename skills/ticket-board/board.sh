#!/usr/bin/env bash
# Prints the Ticket board for the terminal and changes nothing. Run from the
# repo root. Every directory under .scratch/ with tickets in issues/ is a
# feature, listed in name order with its Open tickets in number order. Each
# line is the number, the title, then the ticket status, the type (when the
# ticket has one), blocked or free, and the frontier marker, each in brackets.
# Ticket rules (status, blockers, open, frontier) come from lib/tickets.sh.

set -u
. "$(dirname "${BASH_SOURCE[0]}")/../../lib/tickets.sh" || exit 1
export LC_ALL=C

# Title: the first `# ` heading, without its number prefix (`02: `, `02 - `).
title_of() {
  sed -n 's/^#[[:space:]]\{1,\}//p' "$1" | head -1 | tr -d '\r' | sed 's/^[0-9][0-9]*[[:space:]]*[:.)-]*[[:space:]]*//'
}
# Type: first `Type:` line, with or without bold, as status_of reads `Status:`.
type_of() { sed -n 's/^\**Type:\**[[:space:]]*\([^[:space:]]*\).*/\1/p' "$1" | head -1 | tr -d '\r'; }

open=0; closed=0
for f in .scratch/*/issues/*.md; do
  [ -f "$f" ] || continue
  if is_open "$f"; then open=$((open + 1)); else closed=$((closed + 1)); fi
done
if [ "$((open + closed))" = 0 ]; then echo "No tickets under .scratch/."; exit 0; fi
echo "Tickets: $open open, $closed closed"

# A feature's ticket files in number order, one per line.
tickets_of() {
  local f
  for f in "$1"/issues/*.md; do [ -f "$f" ] && printf '%s\t%s\n' "$(( 10#$(num_of "$f") ))" "$f"; done | sort -n -k1,1 | cut -f2-
}

for d in .scratch/*/; do
  d="${d%/}"
  ls "$d"/issues/*.md >/dev/null 2>&1 || continue
  echo
  echo "$(basename "$d")"
  fr="$(frontier_of "$d/issues")"
  nums=(); titles=(); attrs=(); width=0
  while IFS= read -r f; do
    is_open "$f" || continue
    st="$(status_of "$f")"
    a="[${st:-unknown}]"
    ty="$(type_of "$f")"
    [ -n "$ty" ] && a="$a [type: $ty]"
    blk="$(open_blockers_of "$f" | paste -sd, - | sed 's/,/, /g')"
    if [ -n "$blk" ]; then a="$a [blocked by $blk]"; else a="$a [free]"; fi
    [ "$f" = "$fr" ] && a="$a [frontier]"
    t="$(title_of "$f")"
    [ "${#t}" -gt "$width" ] && width="${#t}"
    nums+=("$(num_of "$f")"); titles+=("$t"); attrs+=("$a")
  done < <(tickets_of "$d")
  [ "${#nums[@]}" = 0 ] && echo "  (no open tickets)"
  for i in "${!nums[@]}"; do
    printf '  %-3s %-*s  %s\n' "${nums[$i]}" "$width" "${titles[$i]}" "${attrs[$i]}"
  done
done
