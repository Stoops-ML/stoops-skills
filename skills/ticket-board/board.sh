#!/usr/bin/env bash
# Prints the Ticket board for the terminal and changes no ticket file. Run from
# the repo root.
#   board.sh [--all] [--html] [feature]
# Every directory under .scratch/ with tickets in issues/, a spec.md or a map.md
# is a feature, listed in name order with its Open tickets in number order (or a
# note when it has no tickets yet). --all adds the closed tickets, and a feature
# name limits the board to that feature. A Spec with no tickets whose own Status
# is resolved or wontfix is noted `(spec resolved, no tickets)` or `(spec wontfix,
# no tickets)` rather than `(spec, no tickets yet)`, in every view. Each line is the number, the title,
# then the ticket status, the type (when the ticket has one), blocked or free
# (open tickets only), and the frontier marker, each in brackets.
# --html also writes the same tickets as JSON into a self-contained page at
# .scratch/.status/index.html (rewritten each run, ignored by git through its own
# .gitignore) and prints its path last.
# Ticket rules (status, blockers, open, frontier) come from lib/tickets.sh.

set -u
. "$(dirname "${BASH_SOURCE[0]}")/../../lib/tickets.sh" || exit 1
export LC_ALL=C

usage() { echo "Usage: board.sh [--all] [--html] [feature]" >&2; exit 2; }
all=no; html=no; named=no; name=""
for arg in "$@"; do
  case "$arg" in
    --all) all=yes ;;
    --html) html=yes ;;
    -*) usage ;;
    *) [ "$named" = no ] || usage; named=yes; name="${arg%/}" ;;
  esac
done

# Title: the first `# ` heading, without its number prefix (`02: `, `02 - `).
title_of() {
  sed -n 's/^#[[:space:]]\{1,\}//p' "$1" | head -1 | tr -d '\r' | sed 's/^[0-9][0-9]*[[:space:]]*[:.)-]*[[:space:]]*//'
}
# With --html, each feature and ticket is collected raw as one field per line in $records
# (feature: F, name, note; ticket: T, feature, number, title, status, type, open, frontier,
# blockers space-separated; an empty field is null), and encode_page turns them all into the
# page's JSON in one perl process. `<`, `>` and `&` are escaped so the data can't close the
# page's <script> element; control characters other than tab are dropped (newlines already
# here, so a field can't shift the ones after it).
records=""
record() { local r; printf -v r '%s\n' "${@//$'\n'/}"; records+="$r"; }
encode_page() {   # encode_page <all> <open> <closed>, reading $records on stdin
  perl -MJSON::PP -e '
    binmode STDIN; binmode STDOUT;
    my ($all, $open, $closed) = @ARGV;
    my $js = JSON::PP->new->allow_nonref;
    sub field { my $v = <STDIN>; defined $v or die "board.sh: truncated page data\n"; chomp $v; $v }
    sub json_or_null {
      my $v = shift; return "null" if $v eq "";
      $v =~ tr/\x00-\x08\x0a-\x1f//d;
      my $e = $js->encode($v); $e =~ s/</\\u003c/g; $e =~ s/>/\\u003e/g; $e =~ s/&/\\u0026/g; $e;
    }
    my (@features, @tickets);
    while (defined(my $kind = <STDIN>)) {
      chomp $kind;
      if ($kind eq "F") {
        my ($name, $note) = map { json_or_null(field()) } 1 .. 2;
        push @features, "{\"name\":$name,\"note\":$note}";
      } elsif ($kind eq "T") {
        my ($feature, $number, $title, $status, $type) = map { json_or_null(field()) } 1 .. 5;
        my ($open_t, $frontier, $blockers) = map { field() } 1 .. 3;
        my $blocked = join ",", map { json_or_null($_) } split / /, $blockers;
        push @tickets, "{\"feature\":$feature,\"number\":$number,\"title\":$title,\"status\":$status,\"type\":$type,\"open\":$open_t,\"blockedBy\":[$blocked],\"frontier\":$frontier}";
      } else { die "board.sh: bad page data record \"$kind\"\n" }
    }
    print "{\"all\":$all,\"features\":[", join(",", @features), "],\"counts\":{\"open\":$open,\"closed\":$closed},\"tickets\":[", join(",", @tickets), "]}";
  ' "$@"
}
# A feature directory's tickets in number order, one path per line.
tickets_of() {
  local f
  for f in "$1"/issues/*.md; do is_ticket "$f" && printf '%s\t%s\n' "$(( 10#$(num_of "$f") ))" "$f"; done | sort -n -k1,1 | cut -f2-
}

# Each feature directory, with its tickets (newline-separated) at the same index.
features=(); feature_tickets=()
for feature in .scratch/*/; do
  feature="${feature%/}"
  tickets="$(tickets_of "$feature")"
  if [ -n "$tickets" ] || [ -f "$feature/spec.md" ] || [ -f "$feature/map.md" ]; then
    features+=("$feature"); feature_tickets+=("$tickets")
  fi
done
if [ "$named" = yes ]; then
  found=""
  for i in "${!features[@]}"; do [ "${features[$i]}" = ".scratch/$name" ] && found="$i"; done
  if [ -z "$found" ]; then
    list=""; for feature in "${features[@]+"${features[@]}"}"; do list="$list${list:+, }$(basename "$feature")"; done
    echo "No feature named '$name' under .scratch/. Known features: ${list:-none}." >&2
    exit 1
  fi
  features=("${features[$found]}"); feature_tickets=("${feature_tickets[$found]}")
fi

open=0; closed=0
for tickets in "${feature_tickets[@]+"${feature_tickets[@]}"}"; do
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    if is_open "$f"; then open=$((open + 1)); else closed=$((closed + 1)); fi
  done <<< "$tickets"
done
if [ "$((open + closed))" != 0 ]; then echo "Tickets: $open open, $closed closed"
else echo "No tickets under .scratch/${name:+$name/}."; fi

for i in "${!features[@]}"; do
  feature="${features[$i]}"; fname="$(basename "$feature")"
  echo
  echo "$fname"
  note=""
  if [ -z "${feature_tickets[$i]}" ]; then
    if [ -f "$feature/spec.md" ]; then
      # A Spec worked without tickets is closed on its own Status line.
      spec_status="$(status_of "$feature/spec.md")"
      case "$spec_status" in
        resolved|wontfix) note="spec $spec_status, no tickets" ;;
        *) note="spec, no tickets yet" ;;
      esac
    else note="map, no tickets yet"; fi
    echo "  ($note)"
  fi
  [ "$html" = yes ] && record F "$fname" "$note"
  [ -n "$note" ] && continue
  frontier="$(frontier_of "$feature/issues")"
  nums=(); titles=(); lens=(); attrs=(); width=0
  while IFS= read -r f; do
    # The open blockers' numbers, comma-separated for the board and space-separated for the page.
    blockers=""; blocked_raw=""
    if is_open "$f"; then
      open_json=true
      while IFS= read -r b; do
        blockers="$blockers${blockers:+, }$b"; blocked_raw="$blocked_raw${blocked_raw:+ }$b"
      done < <(open_blockers_of "$f")
      if [ -n "$blockers" ]; then marker="[blocked by $blockers]"; else marker="[free]"; fi
    else
      [ "$all" = yes ] || continue
      open_json=false
      marker=""
    fi
    status="$(status_of "$f")"; status="${status:-unknown}"
    attr="[$status]"
    type="$(field_of Type "$f")"
    [ -n "$type" ] && attr="$attr [type: $type]"
    [ -n "$marker" ] && attr="$attr $marker"
    if [ "$f" = "$frontier" ]; then frontier_json=true; attr="$attr [frontier]"; else frontier_json=false; fi
    title="$(title_of "$f")"; num="$(num_of "$f")"
    # The title's length in characters: its bytes less the UTF-8 continuation bytes
    # (0x80-0xBF), the same under any locale (here LC_ALL=C, where ${#...} counts bytes).
    stripped="${title//[$'\x80'-$'\xbf']/}"; len="${#stripped}"
    [ "$len" -gt "$width" ] && width="$len"
    nums+=("$num"); titles+=("$title"); lens+=("$len"); attrs+=("$attr")
    [ "$html" = yes ] && record T "$fname" "$num" "$title" "$status" "$type" "$open_json" "$frontier_json" "$blocked_raw"
  done <<< "${feature_tickets[$i]}"
  [ "${#nums[@]}" = 0 ] && echo "  (no open tickets)"
  for j in "${!nums[@]}"; do
    # Padded to the width in characters by hand: printf's %-*s pads by bytes.
    printf '  %-3s %s%*s  %s\n' "${nums[$j]}" "${titles[$j]}" "$((width - lens[j]))" "" "${attrs[$j]}"
  done
done

# The page: page.html with its @@DATA@@ line replaced by the JSON and
# @@GENERATED@@ by the time.
[ "$html" = yes ] || exit 0
page=.scratch/.status/index.html
mkdir -p .scratch/.status || exit 1
printf '*\n' > .scratch/.status/.gitignore || exit 1
generated="$(date -u '+%Y-%m-%d %H:%M UTC')"
if [ "$all" = yes ]; then all_json=true; else all_json=false; fi
data="$(printf '%s' "$records" | encode_page "$all_json" "$open" "$closed")" || exit 1
while IFS= read -r line || [ -n "$line" ]; do
  line="${line%$'\r'}"
  if [ "$line" = "@@DATA@@" ]; then printf '%s\n' "$data"; else printf '%s\n' "${line//@@GENERATED@@/$generated}"; fi
done < "$(dirname "${BASH_SOURCE[0]}")/page.html" > "$page" || exit 1
echo
echo "Page: $(cd .scratch/.status && { pwd -W 2>/dev/null || pwd; })/index.html"
