#!/usr/bin/env bash
# Prints the Ticket board for the terminal and changes no ticket file. Run from
# the repo root.
#   board.sh [--all] [--html] [--no-open] [feature]
# Every directory under .scratch/ with tickets in issues/, a spec.md or a map.md
# is a feature, listed in name order with its Open tickets in number order (or a
# note when it has no tickets yet). --all adds the closed tickets, and a feature
# name limits the board to that feature. A Spec with no tickets whose own Status
# is resolved or wontfix is noted `(spec resolved, no tickets)` or `(spec wontfix,
# no tickets)` rather than `(spec, no tickets yet)`, in every view. Each line is
# the number, the title, then the ticket status, the type (when the ticket has
# one), blocked or free (open tickets only), and the frontier marker, each in
# brackets.
# --html also writes every feature and ticket, open and closed, whatever --all and
# the feature name say, as JSON into a self-contained page at
# .scratch/.status/index.html (rewritten each run, ignored by git through its own
# .gitignore), with the path and text of each ticket, Spec and map, each ticket's
# criteria (ticked and all checkbox lines outside fenced code), each Feature's Up
# next command and the time it was written, prints its path
# last and opens it with the platform's opener. Each page written has its own version,
# which version.js beside it repeats, so that an open tab can tell it has been
# rewritten and reload. Each file is replaced whole, and neither until both are written.
# Once written, the page follows the tickets until it is deleted: hooks/board-refresh.sh
# runs this script with --html --no-open when something under .scratch/ has changed.
# The hook adds to version.js that such a rewrite failed; replacing the file clears that.
# The page's modification time is the moment this run began reading, not when it finished:
# hooks/board-refresh.sh rewrites the page when the tickets changed after it (the rules are
# in lib/board-rewrite.sh), and a run leaves a page in place whose run began reading later
# than it did. A run that can't put version.js beside a page in place sets that time back, so
# that the hook tries again.
# A feature name is also the feature the page starts on. --no-open writes the page without
# opening it, and does nothing without --html. The run neither waits for the opener nor
# fails when it does, or when there is none.
# Ticket rules (status, blockers, open, frontier) and the parsing of titles come
# from lib/tickets.sh, which reads each ticket once. Process starts are slow on
# Windows, so nothing here starts one (or a subshell) per feature or ticket.

set -u
here="${BASH_SOURCE[0]%/*}"; [ "$here" != "${BASH_SOURCE[0]}" ] || here=.
. "$here/../../lib/tickets.sh" || exit 1
export LC_ALL=C

usage() { echo "Usage: board.sh [--all] [--html] [--no-open] [feature]" >&2; exit 2; }
all=no; html=no; opening=yes; named=no; name=""
for arg in "$@"; do
  case "$arg" in
    --all) all=yes ;;
    --html) html=yes ;;
    --no-open) opening=no ;;
    -*) usage ;;
    *) [ "$named" = no ] || usage; named=yes; name="${arg%/}" ;;
  esac
done

# With --html, each feature and ticket is collected raw as one field per line in $records
# (feature: F, name, note, whether its Spec closed it without tickets, its frontier ticket;
# ticket: T, feature, path, number, title, status, type, whether it has no status, open,
# frontier, open blockers, all blockers as written, both space-separated; an empty field is null), and write_page turns them all into the page's
# two JSON elements in one perl process: the board's data, and the text of each ticket, Spec
# and map by path, which perl finds and reads there too, so no process is started per file. The same
# process writes the page, since bash is slow to copy a file of page.html's size. Titles and other fields drop
# control characters other than tab (newlines already here, so a field can't shift the ones
# after it); a text keeps every byte. `<`, `>` and `&` are escaped so neither element can be
# closed from inside.
records=""
record() { local r; printf -v r '%s\n' "${@//$'\n'/}"; records+="$r"; }
# The page is page.html with its @@DATA@@ line replaced by the two elements and @@GENERATED@@
# by the time, with LF line endings. It is left as it was when anything can't be read.
write_page() {   # write_page <root> <open> <closed> <start feature or empty> <page.html> <page> <version file> <when reading began>, reading $records on stdin
  perl -MJSON::PP -MTime::HiRes=gettimeofday,sleep,stat,utime -e '
    binmode STDIN; binmode STDOUT;
    my ($root, $open, $closed, $start, $source, $page, $version_file, $began) = @ARGV;
    my $js = JSON::PP->new->allow_nonref;
    sub field { my $v = <STDIN>; defined $v or die "board.sh: truncated page data\n"; chomp $v; $v }
    sub json { my $e = $js->encode($_[0]); $e =~ s/</\\u003c/g; $e =~ s/>/\\u003e/g; $e =~ s/&/\\u0026/g; $e }
    sub json_or_null {
      my $v = shift; return "null" if $v eq "";
      $v =~ tr/\x00-\x08\x0a-\x1f//d; json($v);
    }
    sub list { "[" . join(",", map { json_or_null($_) } split / /, $_[0]) . "]" }
    sub element { qq{<script type="application/json" id="$_[0]">\n$_[1]\n</script>\n} }
    our @texts;
    my (@features, @tickets);
    sub collect_text {   # collect_text <path>: adds the file to the texts, under its path, and returns it
      my $path = shift;
      open my $file, "<:raw", $path or die "board.sh: cannot read $path: $!\n";
      local $/;
      my $text = <$file>;
      push @texts, json_or_null($path) . ":" . json($text // "");
      $text // ""
    }
    # The checkbox lines of a ticket, as [ticked, all], or null when it has none. Lines inside
    # fenced code are not its criteria.
    sub criteria {
      (my $text = shift) =~ s/^\xEF\xBB\xBF//;
      my ($fence, $done, $all) = ("", 0, 0);
      for (split /\r\n?|\n/, $text) {
        if ($fence ne "") {
          my ($mark, $length) = (substr($fence, 0, 1), length $fence);
          $fence = "" if /^\s*(?:\Q$mark\E){$length,}\s*$/;
        } elsif (/^\s*(?:(?:[-*+]|\d{1,9}[.)]) +)?(`{3,}(?!.*`)|~{3,})/) {
          $fence = $1;
        } elsif (/^[ \t]*(?:[-*+]|\d{1,9}[.)]) +\[([ xX])\](?: |$)/) {
          $all++;
          $done++ if $1 ne " ";
        }
      }
      $all ? "[$done,$all]" : "null"
    }
    while (defined(my $kind = <STDIN>)) {
      chomp $kind;
      if ($kind eq "F") {
        my ($name, $note, $spec_closed, $first) = map { field() } 1 .. 4;
        my $dir = ".scratch/$name";
        my %doc;
        for ("spec", "map") {
          my $path = "$dir/$_.md";
          $doc{$_} = -f $path ? json_or_null($path) : "null";
          collect_text($path) if -f $path;
        }
        # A map with no Spec is still being charted; anything else is implemented.
        my $next = $first eq "" ? "" : -f "$dir/map.md" && !-f "$dir/spec.md" ? "/wayfinder $dir/map.md" : "/implement $first";
        push @features, "{\"name\":" . json_or_null($name) . ",\"path\":" . json_or_null($dir) . ",\"spec\":$doc{spec},\"map\":$doc{map},\"note\":" . json_or_null($note) . ",\"specClosed\":$spec_closed,\"next\":" . json_or_null($next) . "}";
      } elsif ($kind eq "T") {
        my $feature = json_or_null(field());
        my $path = field();
        my ($number, $title, $status, $type) = map { json_or_null(field()) } 1 .. 4;
        my ($no_status, $open_t, $frontier) = map { field() } 1 .. 3;
        my ($open_blockers, $blockers) = map { list(field()) } 1 .. 2;
        my $key = json_or_null($path);
        my $criteria = criteria(collect_text($path));
        push @tickets, "{\"feature\":$feature,\"path\":$key,\"number\":$number,\"title\":$title,\"status\":$status,\"type\":$type,\"open\":$open_t,\"blockedBy\":$open_blockers,\"blockers\":$blockers,\"frontier\":$frontier,\"noStatus\":$no_status,\"criteria\":$criteria}";
      } else { die "board.sh: bad page data record \"$kind\"\n" }
    }
    my $now = time;
    my $version = join "-", gettimeofday(), $$;
    my $data = element("board-data", "{\"root\":" . json_or_null($root) . ",\"generated\":" . $now . ",\"version\":" . json($version) . ",\"start\":" . json_or_null($start) . ",\"features\":[" . join(",", @features) . "],\"counts\":{\"open\":$open,\"closed\":$closed},\"tickets\":[" . join(",", @tickets) . "]}")
      . element("board-texts", "{" . join(",", @texts) . "}");
    my @at = gmtime $now;
    my $generated = sprintf "%04d-%02d-%02d %02d:%02d UTC", $at[5] + 1900, $at[4] + 1, @at[3, 2, 1];
    open my $in, "<:raw", $source or die "board.sh: cannot read $source: $!\n";
    my $html = do { local $/; <$in> };
    $html =~ s/\r$//mg;
    $html =~ s/(?<!\n)\z/\n/;
    $html =~ s/\@\@GENERATED\@\@/$generated/g;
    $html =~ s/^\@\@DATA\@\@\n/$data/m;
    # Both files are whole before either is put in place, the page first: a tab that sees the
    # new version finds the new page.
    my %whole;   # the finished file beside each one it will replace
    # A run that ends with a page in place and not its version file sets the time of the page
    # back, so that the hook takes it for behind, records the failure and tries again.
    my $unversioned;
    END { my $code = $?; unlink values %whole; utime 0, 0, $page if $unversioned; $? = $code }
    $SIG{TERM} = sub { exit 1 };   # so that END runs when the hook gives up on this run
    sub finish {   # finish <file> <text>
      my ($file, $text) = @_;
      $whole{$file} = "$file.$version";
      open my $out, ">:raw", $whole{$file} or die "board.sh: cannot write $file: $!\n";
      print $out $text and close $out or die "board.sh: cannot write $file: $!\n";
    }
    sub replace {   # replace <file>; Windows refuses for a moment while another program has the file open
      my ($file, $why) = shift;
      for (1 .. 40) {
        return delete $whole{$file} if rename $whole{$file}, $file;
        $why = $!;
        sleep 0.05;
      }
      die "board.sh: cannot replace $file: $why\n";
    }
    finish($page, $html);
    utime $began, $began, $whole{$page} or die "board.sh: cannot set the time of $page: $!\n";
    sub finish_version { finish($version_file, "window.boardLatest = {\"version\":" . json($_[0]) . "};\n") }
    finish_version($version);
    # A page whose run began reading after this one did has the newer state, so it stays: runs
    # can overlap, and the older one can finish last. (A time still to come is a wrong clock.)
    my $theirs = (stat $page)[9] // 0;
    unless ($theirs > $began && $theirs <= Time::HiRes::time()) {
      replace($page);
      $SIG{TERM} = "IGNORE";   # with the page in place, its version has to follow
      $unversioned = 1;
      replace($version_file);
      $unversioned = 0;
    }
    # Another run may have replaced the page in between, and this one then put its own version over
    # the other. Whichever run writes the version file last looks after it, so the two end up the same.
    for (my $written = $version;;) {
      open my $there, "<:raw", $page or last;
      my ($shown) = do { local $/; <$there> } =~ /,"version":"([-\d]+)"/;
      last if !defined $shown || $shown eq $written;
      $unversioned = 1;
      finish_version($written = $shown);
      replace($version_file);
      $unversioned = 0;
    }
  ' "$@"
}
# A feature directory's tickets in number order, ties in glob order (bytewise, under
# LC_ALL=C), newline-separated in $tickets: an insertion sort of what tickets_load read.
tickets_of() {
  local f n j
  local -a sorted=() keys=()
  tickets_load "$1/issues"
  for f in "${tk_tickets[@]+"${tk_tickets[@]}"}"; do
    n=$((10#${TK_NUM[$f]})); j=${#sorted[@]}
    while [ "$j" -gt 0 ] && [ "${keys[j - 1]}" -gt "$n" ]; do
      sorted[j]="${sorted[j - 1]}"; keys[j]="${keys[j - 1]}"; j=$((j - 1))
    done
    sorted[j]="$f"; keys[j]="$n"
  done
  tickets=""
  for f in "${sorted[@]+"${sorted[@]}"}"; do tickets+="${tickets:+$'\n'}$f"; done
}

# When reading began, to the microsecond where bash can tell (5.0 on), else the whole second.
# The page's directory is made first, since making it changes .scratch/; a failure is
# reported when the page is written.
if [ "$html" = yes ]; then
  [ -d .scratch/.status ] || mkdir -p .scratch/.status 2>/dev/null
  began="${EPOCHREALTIME:-}"; [ -n "$began" ] || printf -v began '%(%s)T' -1
fi

# Each feature directory, with its tickets (newline-separated) at the same index.
features=(); feature_tickets=()
for feature in .scratch/*/; do
  feature="${feature%/}"
  tickets_of "$feature"
  if [ -n "$tickets" ] || [ -f "$feature/spec.md" ] || [ -f "$feature/map.md" ]; then
    features+=("$feature"); feature_tickets+=("$tickets")
  fi
done
# The index of the named feature, the one the terminal board is limited to.
found=""
if [ "$named" = yes ]; then
  for i in "${!features[@]}"; do [ "${features[$i]}" = ".scratch/$name" ] && found="$i"; done
  if [ -z "$found" ]; then
    list=""; for feature in "${features[@]+"${features[@]}"}"; do list="$list${list:+, }${feature##*/}"; done
    echo "No feature named '$name' under .scratch/. Known features: ${list:-none}." >&2
    exit 1
  fi
fi

# The terminal board counts the features it lists; the page counts them all.
is_listed() { [ -z "$found" ] || [ "$1" = "$found" ]; }   # is_listed <feature index>
open=0; closed=0; page_open=0; page_closed=0
for i in "${!features[@]}"; do
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    if ticket_is_open "$f"; then is_open=1; else is_open=0; fi
    page_open=$((page_open + is_open)); page_closed=$((page_closed + 1 - is_open))
    if is_listed "$i"; then open=$((open + is_open)); closed=$((closed + 1 - is_open)); fi
  done <<< "${feature_tickets[$i]}"
done
if [ "$((open + closed))" != 0 ]; then echo "Tickets: $open open, $closed closed"
else echo "No tickets under .scratch/${name:+$name/}."; fi

for i in "${!features[@]}"; do
  feature="${features[$i]}"; fname="${feature##*/}"
  # A feature the terminal board leaves out is still in the page.
  if is_listed "$i"; then listed=yes; else listed=no; fi
  [ "$listed" = yes ] || [ "$html" = yes ] || continue
  if [ "$listed" = yes ]; then echo; echo "$fname"; fi
  note=""; spec_closed=false
  if [ -z "${feature_tickets[$i]}" ]; then
    if [ -f "$feature/spec.md" ]; then
      # A Spec worked without tickets is closed on its own Status line.
      if ticket_is_open "$feature/spec.md"; then note="spec, no tickets yet"
      else note="spec ${TK_STATUS[$feature/spec.md]}, no tickets"; spec_closed=true; fi
    else note="map, no tickets yet"; fi
    [ "$listed" = no ] || echo "  ($note)"
  fi
  frontier=""
  if [ -z "$note" ]; then tickets_frontier "$feature/issues"; frontier="$tk_frontier"; fi
  [ "$html" = yes ] && record F "$fname" "$note" "$spec_closed" "$frontier"
  [ -n "$note" ] && continue
  nums=(); titles=(); lens=(); attrs=(); width=0
  while IFS= read -r f; do
    # The open blockers' numbers, comma-separated for the board and space-separated for the page.
    blockers=""; blocked_raw=""
    if ticket_is_open "$f"; then
      open_json=true
      ticket_open_blockers "$f"
      for b in "${tk_open_blockers[@]+"${tk_open_blockers[@]}"}"; do
        blockers="$blockers${blockers:+, }$b"; blocked_raw="$blocked_raw${blocked_raw:+ }$b"
      done
      if [ -n "$blockers" ]; then marker="[blocked by $blockers]"; else marker="[free]"; fi
    else
      [ "$all" = yes ] || [ "$html" = yes ] || continue
      open_json=false
      marker=""
    fi
    status="${TK_STATUS[$f]}"
    if [ -n "$status" ]; then no_status=false; else status=unknown; no_status=true; fi
    attr="[$status]"
    type="${TK_TYPE[$f]}"
    [ -n "$type" ] && attr="$attr [type: $type]"
    [ -n "$marker" ] && attr="$attr $marker"
    if [ "$f" = "$frontier" ]; then frontier_json=true; attr="$attr [frontier]"; else frontier_json=false; fi
    title="${TK_TITLE[$f]}"; num="${TK_NUM[$f]}"
    [ "$html" = yes ] && record T "$fname" "$f" "$num" "$title" "$status" "$type" "$no_status" "$open_json" "$frontier_json" "$blocked_raw" "${TK_BLOCKERS[$f]}"
    [ "$listed" = yes ] || continue
    [ "$open_json" = true ] || [ "$all" = yes ] || continue
    # The title's length in characters: its bytes less the UTF-8 continuation bytes
    # (0x80-0xBF), the same under any locale (here LC_ALL=C, where ${#...} counts bytes).
    stripped="${title//[$'\x80'-$'\xbf']/}"; len="${#stripped}"
    [ "$len" -gt "$width" ] && width="$len"
    nums+=("$num"); titles+=("$title"); lens+=("$len"); attrs+=("$attr")
  done <<< "${feature_tickets[$i]}"
  [ "$listed" = yes ] || continue
  [ "${#nums[@]}" = 0 ] && echo "  (no open tickets)"
  for j in "${!nums[@]}"; do
    # Padded to the width in characters by hand: printf's %-*s pads by bytes.
    printf '  %-3s %s%*s  %s\n' "${nums[$j]}" "${titles[$j]}" "$((width - lens[j]))" "" "${attrs[$j]}"
  done
done

[ "$html" = yes ] || exit 0
page=.scratch/.status/index.html; version_file=.scratch/.status/version.js
[ -d .scratch/.status ] || mkdir -p .scratch/.status || exit 1
printf '*\n' > .scratch/.status/.gitignore || exit 1
# The repo root as the system writes it, but with forward slashes (the page turns them).
root="$(pwd -W 2>/dev/null || pwd)"
printf '%s' "$records" | write_page "$root" "$page_open" "$page_closed" "$name" "$here/page.html" "$page" "$version_file" "$began" || exit 1
page_abs="${root%/}/$page"
echo
echo "Page: $page_abs"
[ "$opening" = yes ] || exit 0
# Git for Windows' bash calls itself msys or cygwin, by version. There the opener is
# rundll32, which takes the whole rest of its command line as the path: explorer.exe
# splits it at a comma and opens Documents instead.
case "$OSTYPE" in
  msys*|cygwin*) opener=(rundll32.exe url.dll,FileProtocolHandler); page_abs="${page_abs//\//\\}" ;;
  darwin*) opener=(open) ;;
  *) opener=(xdg-open) ;;
esac
# In the background with nothing attached, so the run neither waits for the browser
# nor passes on what the opener prints or returns.
"${opener[@]}" "$page_abs" </dev/null >/dev/null 2>&1 &
