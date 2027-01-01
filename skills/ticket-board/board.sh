#!/usr/bin/env bash
# Prints the Ticket board for the terminal and changes no ticket file. Works from
# the repo root wherever it is run, and covers the whole repo.
#   board.sh [--all] [--html] [--no-open] [feature]
# Every directory under a .scratch/ with tickets in issues/, a spec.md or a map.md
# is a feature: the root's .scratch/, and each Component's (a subfolder with its own
# .scratch/ or docs/requirements/, found as the comments below say). Root features are
# listed first, by their bare names, then each Component's in Component order, named
# <component>/<feature>; each in name order with its Open tickets in number order (or a
# note when it has no tickets yet). --all adds the closed tickets, and a feature
# name limits the board: a Component (all its own features), a <component>/<feature>
# (that one) or a bare name (every feature of that name). A Spec with no tickets whose own Status
# is resolved or wontfix is noted `(spec resolved, no tickets)` or `(spec wontfix,
# no tickets)` rather than `(spec, no tickets yet)`, in every view. Each line is
# the number, the title, then the ticket status, the type (when the ticket has
# one), blocked or free (open tickets only), and the frontier marker, each in
# brackets. A blocker in the same Feature is named by its number, one in another by
# <feature> <number> (<component>/<feature> in a Component), and one that names no
# ticket as written, marked `(broken)`.
# --html also writes every feature and ticket, open and closed, whatever --all and
# the feature name say, as JSON into a self-contained page at
# .scratch/.status/index.html at the repo root (rewritten each run, ignored by git through its own
# .gitignore), with the path and text of each ticket, Spec and map, each ticket's
# criteria (ticked and all checkbox lines outside fenced code), each Feature's Up
# next command and the time it was written, prints its path
# last and opens it with the platform's opener. Each page written has its own version,
# which version.js beside it repeats, so that an open tab can tell it has been
# rewritten and reload. Each file is replaced whole, and neither until both are written.
# Once written, the page follows the tickets until it is deleted: hooks/board-refresh.sh
# runs this script with --html --no-open when something under a .scratch/, the root's or a
# Component's, has changed. What the hook looks at is listed beside the page (lib/board-changes.pl).
# The hook adds to version.js that such a rewrite failed; replacing the file clears that.
# The page's modification time is the moment this run began reading, not when it finished:
# hooks/board-refresh.sh rewrites the page when the tickets changed after it (the rules are
# in lib/board-rewrite.sh), and a run leaves a page in place whose run began reading later
# than it did. A run that can't put version.js beside a page in place sets that time back, so
# that the hook tries again.
# A name that picks one feature is also the feature the page starts on. A name can match more
# than one way (a Component and a Feature of that name): the board then shows them all. --no-open writes the page without
# opening it, and does nothing without --html. The run neither waits for the opener nor
# fails when it does, or when there is none.
# Ticket rules (status, blockers, open, frontier) and the parsing of titles come
# from lib/tickets.sh, which reads each ticket once. Process starts are slow on
# Windows, so nothing here starts one (or a subshell) per Component, feature or ticket.
# Needs bash 4.4 or later (associative arrays, namerefs, and `wait` on a process substitution).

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
# (feature: F, name, directory, note, whether its Spec closed it without tickets, its frontier ticket;
# ticket: T, feature, path, number, title, status, type, whether it has no status, open,
# frontier, the blockers that block as the board names them, all blockers, the broken ones,
# each list tab-separated; an empty field is null), and write_page turns them all into the page's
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
write_page() {   # write_page <root> <open> <closed> <start feature or empty> <page.html> <page> <version file> <when reading began> <board-changes.pl>, reading $records on stdin
  perl -MJSON::PP -MTime::HiRes=gettimeofday,sleep,stat,utime -e '
    binmode STDIN; binmode STDOUT;
    my ($root, $open, $closed, $start, $source, $page, $version_file, $began, $changes) = @ARGV;
    my $js = JSON::PP->new->allow_nonref;
    sub field { my $v = <STDIN>; defined $v or die "board.sh: truncated page data\n"; chomp $v; $v }
    sub json { my $e = $js->encode($_[0]); $e =~ s/</\\u003c/g; $e =~ s/>/\\u003e/g; $e =~ s/&/\\u0026/g; $e }
    sub json_or_null {
      my $v = shift; return "null" if $v eq "";
      $v =~ tr/\x00-\x08\x0a-\x1f//d; json($v);
    }
    sub list { "[" . join(",", map { json_or_null($_) } split /\t/, $_[0]) . "]" }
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
        my ($name, $dir, $note, $spec_closed, $first) = map { field() } 1 .. 5;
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
        my ($open_blockers, $blockers, $broken) = map { list(field()) } 1 .. 3;
        $broken = $broken eq "[]" ? "" : ",\"broken\":$broken";
        my $key = json_or_null($path);
        my $criteria = criteria(collect_text($path));
        push @tickets, "{\"feature\":$feature,\"path\":$key,\"number\":$number,\"title\":$title,\"status\":$status,\"type\":$type,\"open\":$open_t,\"blockedBy\":$open_blockers,\"blockers\":$blockers,\"frontier\":$frontier,\"noStatus\":$no_status,\"criteria\":$criteria$broken}";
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
    # What the hook looks at to see a change in a Component is brought up to the moment this run
    # began reading, so that it also knows of one that is removed before the hook first looks.
    # The page is written either way.
    if (-e ".git" && open my $in, "<:raw", $changes) {
      eval(do { local $/; <$in> }) and look_around($began, $began, read_list());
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

# The repo's root: the nearest directory up from here with a .git, which is a file in a worktree.
# The board works from there, wherever it is run. Outside a repo it is where it is run.
root="${PWD%/}"
until [ -e "$root/.git" ] || [ -z "$root" ]; do root="${root%/*}"; done
if [ -n "$root" ] || [ -e /.git ]; then cd -- "${root:-/}" || exit 1; in_repo=yes; else in_repo=no; fi

# When reading began, to the microsecond where bash can tell (5.0 on), else the whole second.
# The page's directory is made first, since making it changes .scratch/; a failure is
# reported when the page is written.
if [ "$html" = yes ]; then
  [ -d .scratch/.status ] || mkdir -p .scratch/.status 2>/dev/null
  began="${EPOCHREALTIME:-}"; [ -n "$began" ] || printf -v began '%(%s)T' -1
fi

# The Components: each subfolder with its own .scratch/ or docs/requirements/, found from what git
# lists, so that ignored folders, nested repos and worktrees (git lists neither) are not searched.
# Installed dependencies are left out by name too, since not every repo ignores them. One git
# process, however many Components there are. A Component's Features are the directories of its
# .scratch/ that hold a Spec, a map or a file in issues/; they are checked below as the root's are.
components=()
declare -A component_features=()   # Component -> its Feature directories' names, newline-separated
if [ "$in_repo" = yes ]; then
  while IFS= read -r -d '' p; do
    case "/$p" in */node_modules/*|*/bower_components/*) continue ;; esac
    # The nearest marker from the top: a .scratch/ (then a Feature) or a docs/requirements/.
    s="${p%%/.scratch/*}"; d="${p%%/docs/requirements/*}"
    [[ $p == .scratch/* ]] && s=""
    [[ $p == docs/requirements/* ]] && d=""
    if [ "$s" != "$p" ] && { [ "$d" = "$p" ] || [ "${#s}" -le "${#d}" ]; }; then
      [ -n "$s" ] || continue   # the root's .scratch/, read below as it always was
      f="${p#"$s/.scratch/"}"; f="${f%%/*}"
      [ -n "${component_features[$s]+set}" ] || components+=("$s")
      case $'\n'"${component_features[$s]-}"$'\n' in *$'\n'"$f"$'\n'*) ;; *) component_features[$s]+="${component_features[$s]:+$'\n'}$f" ;; esac
    elif [ "$d" != "$p" ] && [ -n "$d" ]; then
      [ -n "${component_features[$d]+set}" ] || { components+=("$d"); component_features[$d]=""; }
    fi
  done < <(git ls-files -z --cached --others --exclude-standard --full-name -- \
    ':(top,glob)**/.scratch/*/spec.md' ':(top,glob)**/.scratch/*/map.md' ':(top,glob)**/.scratch/*/issues/*.md' \
    ':(top,glob)**/docs/requirements/**' 2>/dev/null)
  wait "$!" || echo "board.sh: git could not list the repo's files, so only the root's .scratch/ is shown." >&2
fi
# sort_paths <array name>: sorts the array's paths bytewise, but with `/` before every other
# byte, so that a Component's nested Components follow it straight away (`app`, `app/sub`, `app-x`).
sort_paths() {
  local -n sorted_="$1"
  local i j p key
  local -a keys_=()
  for ((i = 0; i < ${#sorted_[@]}; i++)); do
    p="${sorted_[i]}"; key="${p//\//$'\001'}"; j=$i
    while [ "$j" -gt 0 ] && [[ ${keys_[j - 1]} > $key ]]; do sorted_[j]="${sorted_[j - 1]}"; keys_[j]="${keys_[j - 1]}"; j=$((j - 1)); done
    sorted_[j]="$p"; keys_[j]="$key"
  done
}
sort_paths components

# Each Feature, root first and then by Component, with its directory, its Component (empty at
# the root) and its tickets (newline-separated) at the same index. A Feature is named by its bare
# name at the root and as <component>/<feature> in a Component.
features=(); feature_dirs=(); feature_components=(); feature_tickets=()
add_feature() {   # add_feature <dir> <component or empty>
  tickets_of "$1"
  if [ -n "$tickets" ] || [ -f "$1/spec.md" ] || [ -f "$1/map.md" ]; then
    features+=("${2:+$2/}${1##*/}"); feature_dirs+=("$1"); feature_components+=("$2"); feature_tickets+=("$tickets")
  fi
}
for feature in .scratch/*/; do add_feature "${feature%/}" ""; done
for c in "${components[@]+"${components[@]}"}"; do
  names=()
  while IFS= read -r f; do [ -n "$f" ] && names+=("$f"); done <<< "${component_features[$c]}"
  sort_paths names
  for f in "${names[@]+"${names[@]}"}"; do add_feature "$c/.scratch/$f" "$c"; done
done

# The Features the terminal board is limited to, when one is named: a Component (all its
# Features), a <component>/<feature> (that one) or a bare name (every Feature of that name).
declare -A chosen=()
known=no start="" shown=".scratch/"
if [ "$named" = yes ] && [ -n "$name" ]; then
  for i in "${!features[@]}"; do
    if [ "${features[$i]}" = "$name" ] || [ "${feature_dirs[$i]##*/}" = "$name" ] || [ "${feature_components[$i]}" = "$name" ]; then
      chosen[$i]=1; known=yes; start="${features[$i]}"; shown="${feature_dirs[$i]}/"
    fi
  done
  [ "${#chosen[@]}" -le 1 ] || { start=""; shown=".scratch/$name/"; }
  for c in "${components[@]+"${components[@]}"}"; do
    [ "$c" = "$name" ] && { known=yes; start=""; shown="$c/.scratch/"; }
  done
fi
if [ "$named" = yes ] && [ "$known" = no ]; then
  list=""; for f in "${features[@]+"${features[@]}"}"; do list="$list${list:+, }$f"; done
  msg="No feature named '$name' under .scratch/. Known features: ${list:-none}."
  if [ "${#components[@]}" != 0 ]; then
    list=""; for c in "${components[@]}"; do list="$list${list:+, }$c"; done
    msg="$msg Known components: $list."
  fi
  echo "$msg" >&2
  exit 1
fi

# blocker_name <ticket path>: how the board names another Feature's ticket, in b:
# <feature> <number>, or <component>/<feature> <number>.
blocker_name() {
  local dir="${1%/issues/*}" component=""
  [[ $dir != */.scratch/* ]] || component="${dir%/.scratch/*}/"
  b="$component${dir##*/} ${TK_NUM[$1]}"
}

# The terminal board counts the features it lists; the page counts them all.
is_listed() { [ "$named" = no ] || [ -n "${chosen[$1]+set}" ]; }   # is_listed <feature index>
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
else echo "No tickets under $shown."; fi

for i in "${!features[@]}"; do
  feature="${feature_dirs[$i]}"; fname="${features[$i]}"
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
  [ "$html" = yes ] && record F "$fname" "$feature" "$note" "$spec_closed" "$frontier"
  [ -n "$note" ] && continue
  nums=(); titles=(); lens=(); attrs=(); width=0
  while IFS= read -r f; do
    if ticket_is_open "$f"; then open_json=true
    else
      [ "$all" = yes ] || [ "$html" = yes ] || continue
      open_json=false
    fi
    # The blockers: those that block, comma-separated for the board; and, tab-separated for
    # the page, those again, every one, and the broken ones.
    blockers=""; blocked_raw=""; every=""; broken=""
    ticket_blockers "$f"
    for k in "${!tk_blockers[@]}"; do
      b="${tk_blockers[k]}"
      every+="${every:+$'\t'}$b"
      case "${tk_blocker_states[k]}" in
        closed) continue ;;
        broken) broken+="${broken:+$'\t'}$b"; b="$b (broken)" ;;
        open) [[ $b != */* ]] || blocker_name "$b" ;;
      esac
      blockers+="${blockers:+, }$b"; blocked_raw+="${blocked_raw:+$'\t'}$b"
    done
    marker=""
    if [ "$open_json" = true ]; then
      if [ -n "$blockers" ]; then marker="[blocked by $blockers]"; else marker="[free]"; fi
    else blocked_raw=""
    fi
    status="${TK_STATUS[$f]}"
    if [ -n "$status" ]; then no_status=false; else status=unknown; no_status=true; fi
    attr="[$status]"
    type="${TK_TYPE[$f]}"
    [ -n "$type" ] && attr="$attr [type: $type]"
    [ -n "$marker" ] && attr="$attr $marker"
    if [ "$f" = "$frontier" ]; then frontier_json=true; attr="$attr [frontier]"; else frontier_json=false; fi
    title="${TK_TITLE[$f]}"; num="${TK_NUM[$f]}"
    [ "$html" = yes ] && record T "$fname" "$f" "$num" "$title" "$status" "$type" "$no_status" "$open_json" "$frontier_json" "$blocked_raw" "$every" "$broken"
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
root_shown="$(pwd -W 2>/dev/null || pwd)"
printf '%s' "$records" | write_page "$root_shown" "$page_open" "$page_closed" "$start" "$here/page.html" "$page" "$version_file" "$began" "$here/../../lib/board-changes.pl" || exit 1
page_abs="${root_shown%/}/$page"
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
