#!/usr/bin/env bash
# Covers: hooks/board-refresh.sh hooks/hooks.json lib/board-rewrite.sh lib/board-changes.pl skills/ticket-board/ lib/tickets.sh
# Tests hooks/board-refresh.sh, which rewrites the Ticket board's page when the
# tickets have changed. Each case has its own scratch repo, in a path with spaces,
# writes a page there with the board script, then feeds the hook an event's JSON on
# stdin and reads the page's data. The command run is the one hooks.json registers
# for that event and tool, so an event that isn't registered fails its cases.
#   bash tests/board-refresh.test.sh [name-prefix ...]
#   SERIAL=1 bash tests/board-refresh.test.sh off:
# Cases run in the background, one per CPU at most, and are printed in case order
# once all are done. SERIAL=1 runs them one at a time and prints as it goes.

set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BOARD="$ROOT/skills/ticket-board/board.sh"
PAGE=.scratch/.status/index.html
tmp="$(mktemp -d)"; trap 'kill $(jobs -p) 2>/dev/null; rm -rf "$tmp"' EXIT
FILTERS=("$@")
JOBS="$(nproc 2>/dev/null || echo 1)"
if [ -n "${SERIAL:-}" ] && [ "$SERIAL" != 0 ]; then JOBS=1; fi
failed=0 ran=0 running=0

# Stubs for every platform's opener, first on PATH: each logs that it ran.
mkdir "$tmp/openers"
for o in rundll32.exe open xdg-open; do printf '#!/usr/bin/env bash\necho "$0" >> "%s"\n' "$tmp/opened" > "$tmp/openers/$o"; done
chmod +x "$tmp/openers"/*
PATH="$tmp/openers:$PATH"
for o in rundll32.exe open xdg-open; do
  "$o"; [ -s "$tmp/opened" ] || { echo "FAIL - setup: the $o stub is not first on PATH, or logs nothing"; exit 1; }
  rm "$tmp/opened"
done

# COMMANDS[<event>:<tool>]: the background command hooks.json registers for it, as Claude Code
# picks it: the matcher, when there is one, names the whole tool.
declare -A COMMANDS=()
while IFS=$'\t' read -r key command; do COMMANDS[$key]="$command"; done < <(perl -MJSON::PP -0777 -ne '
  my $hooks = decode_json($_)->{hooks};
  for my $key ((map { "PostToolUse:$_" } qw(Write Edit MultiEdit NotebookEdit Bash PowerShell)), "UserPromptSubmit:", "Stop:") {
    my ($event, $tool) = split /:/, $key;
    for my $entry (@{ $hooks->{$event} || [] }) {
      next if defined $entry->{matcher} && ($tool // "") !~ /^(?:$entry->{matcher})$/;
      print "$key\t$_->{command}\n" for grep { $_->{type} eq "command" && $_->{shell} eq "bash" && $_->{async} } @{ $entry->{hooks} };
    }
  }' "$ROOT/hooks/hooks.json" | tr -d '\r')

ticket() {   # ticket <dir> <nn> <status> [title]
  mkdir -p "$1/issues"
  printf '# %s: %s\n\n**Blocked by:** none\n\n**Status:** %s\n' "$2" "${4:-Ticket $2}" "$3" > "$1/issues/$2-t.md"
}
FIXTURE="$tmp/fixture"
mkdir -p "$FIXTURE/.scratch/map" "$FIXTURE/src/deep dir"; cd "$FIXTURE" || exit 1
git init -q -b main; git config core.autocrlf false; rm -f .git/hooks/*.sample
ticket .scratch/feat 01 ready-for-agent First; ticket .scratch/feat 02 ready-for-agent Second
echo '# Feat spec' > .scratch/feat/spec.md; echo '# The map' > .scratch/map/map.md; echo code > "src/deep dir/app.ts"
git add -A; git -c user.name=t -c user.email=t@e commit -q -m init

pass() { echo "ok   - $1"; }
fail() { echo "FAIL - $1: $2"; failed=1; }
# A case that prints anything but its result fails, so one never goes on without its page.
write_page() { bash "$BOARD" --html --no-open >/dev/null; [ -f "$PAGE" ] || echo "the board script wrote no page"; }
# What the page shows, a line for each feature, ticket and text (its newlines as spaces).
shown() {
  [ -f "${1:-$PAGE}" ] || { echo "no page"; return; }
  perl -MJSON::PP -0777 -ne 'binmode STDOUT;
    my %d = map { /id="(board-\w+)">\n(.*)/s ? ($1, JSON::PP->new->decode($2)) : () } split m{\n</script>}, $_;
    print "feature $_->{name}\n" for @{ $d{"board-data"}{features} };
    print "ticket $_->{path} $_->{status} $_->{title}\n" for @{ $d{"board-data"}{tickets} };
    my $t = $d{"board-texts"};
    for (sort keys %$t) { (my $text = $t->{$_}) =~ s/\s+/ /g; print "text $_ $text\n" }' "${1:-$PAGE}"
}
version() { grep -o '"version":"[-0-9]*"' "${1:-$PAGE}" 2>/dev/null || echo none; }
tree() { git add -A && git write-tree; }   # every file git doesn't ignore, by content
native() { local d; d="$(cd "$1" && { pwd -W 2>/dev/null || pwd; })"; [[ $d != ?:/* ]] || d="${d//\//\\}"; printf '%s' "$d"; }

# feed <event:tool> <json> [dir]: runs the registered command as Claude Code does, from <dir>.
# Whatever it prints, and any exit code but 0, is added to $said. $hook_path is its PATH, when set.
said=""
feed() {
  local out code
  [ -n "${COMMANDS[$1]:-}" ] || { said+="[no background hook registered for $1]"; return; }
  out="$(cd "${3:-.}" && printf '%s' "$2" | PATH="${hook_path:-$PATH}" CLAUDE_PLUGIN_ROOT="${plugin:-$ROOT}" bash -c "${COMMANDS[$1]}" 2>&1; echo "exit ${PIPESTATUS[1]}")"
  code="${out##*exit }"; out="${out%exit *}"
  [ -z "$out" ] || said+="[printed: $out]"
  [ "$code" = 0 ] || said+="[exit $code]"
}
# fire <event:tool> [dir]: the event as Claude Code sends it, with <dir> as its working directory.
# The tool's input names another cwd, inside a string, which isn't the event's.
fire() {
  feed "$1" "$(perl -MJSON::PP -e '
    my ($event, $tool) = split /:/, $ARGV[0];
    my $j = JSON::PP->new->canonical;
    my $text = $j->encode({ cwd => "/nowhere" });
    print q({"session_id":"s","transcript_path":"/t.jsonl","cwd":) . $j->allow_nonref->encode($ARGV[1]) . q(,"hook_event_name":) . $j->encode($event)
      . ($tool ? q(,"tool_name":) . $j->encode($tool) . q(,"tool_input":{"content":) . $j->encode($text) . "}" : "") . "}"' \
    "$1" "$(native "${2:-.}")")"
}

# queue <name> <check> [args...]: runs the check in its own copy of the fixture.
NAMES=()
queue() {
  local name="$1" p wanted=no; shift
  [ "${#FILTERS[@]}" != 0 ] || wanted=yes
  for p in "${FILTERS[@]+"${FILTERS[@]}"}"; do [[ $name != "$p"* ]] || wanted=yes; done
  [ "$wanted" = yes ] || return 0
  ran=$((ran + 1)); NAMES[ran]="$name"
  if [ "$JOBS" -gt 1 ] && [ "$running" -ge "$JOBS" ]; then wait -n; running=$((running - 1)); fi
  ( dir="$tmp/case $ran"; cp -r "$FIXTURE" "$dir" && cd "$dir" && "$1" "$name" "${@:2}" ) > "$tmp/out-$ran" 2>&1 &
  if [ "$JOBS" -gt 1 ]; then running=$((running + 1)); else wait $!; report "$ran"; fi
}
report() {
  local out; out="$(< "$tmp/out-$1")"
  [ -n "$out" ] || out="FAIL - ${NAMES[$1]}: printed no result"
  printf '%s\n' "$out"
  [[ $out == "ok   - "* && $out != *$'\n'* ]] || failed=1
}

# reaches <name> <event:tool> <dir> <regex> <change...>: a line of the page matches the regex
# (or, after a `!`, none does any more) once the change was made and the event came.
c_reaches() {
  local name="$1" event="$2" dir="$3" regex="$4" want=1 before after changed; shift 4
  [[ $regex != '!'* ]] || { want=0; regex="${regex#!}"; }
  write_page; before="$(shown | grep -Ecx "$regex")"
  "$@"; changed="$(tree)"
  fire "$event" "$dir"
  after="$(shown | grep -Ecx "$regex")"
  if [ "$before" = "$after" ] || [ "$after" != "$want" ]; then fail "$name" "$before line(s) matched '$regex' before, $after after: $said"$'\n'"$(shown)"
  elif [ -n "$said" ]; then fail "$name" "$said"
  elif [ "$(tree)" != "$changed" ]; then fail "$name" "the hook changed files: $(git status --porcelain)"
  else pass "$name"; fi
}
reaches() { queue "$1" c_reaches "${@:2}"; }

spec() { echo "$1" > "$2"; }   # spec <text> <file>
old_copy() {
  ticket "$PWD.old" 01 resolved Old; touch -d '2020-01-01' "$PWD.old/issues/01-t.md"
  cp -p "$PWD.old/issues/01-t.md" .scratch/feat/issues/01-t.md
}
# rewrites <name>: a change to a ticket still reaches the page here, so a case that saw no rewrite
# saw a hook that was working. Passes the case, unless the hook wasn't silent.
rewrites() {
  local was; was="$(version)"
  ticket .scratch/feat 02 wontfix Last; fire PostToolUse:Edit
  if [ "$was" = "$(version)" ]; then fail "$1" "a change to a ticket didn't rewrite the page either: $said"
  elif [ -n "$said" ]; then fail "$1" "$said"
  else pass "$1"; fi
}
c_unchanged() {
  local was e; write_page; was="$(version)"
  for e in PostToolUse:Bash UserPromptSubmit: Stop:; do fire "$e"; done
  if [ "$was" != "$(version)" ]; then fail "$1" "rewritten with nothing changed since a write by hand"; return; fi
  ticket .scratch/feat 01 claimed; fire Stop:
  if [ "$was" = "$(version)" ]; then fail "$1" "the hook didn't write the page: $said"; return; fi
  was="$(version)"; fire Stop:
  if [ "$was" != "$(version)" ]; then fail "$1" "rewritten with nothing changed since the hook's own write"; return; fi
  rewrites "$1"
}
c_unchanged_elsewhere() {
  local was; write_page; was="$(version)"
  echo more >> "src/deep dir/app.ts"; echo '# Notes' > notes.md; echo '# Notes' > .scratch/.status/notes.md
  fire PostToolUse:Write
  if [ "$was" != "$(version)" ]; then fail "$1" "the page was rewritten"; else rewrites "$1"; fi
}
# The first ticket changes as soon as the write has read it, with the others still to read: a
# write that noted the time once it had read them all would miss the change for good.
c_during() {
  # The board script reads each ticket with mapfile.
  echo 'mapfile() {
    builtin mapfile "$@"
    [ -z "${changed_:-}" ] || return 0
    changed_=1; sleep 0.1; echo "**Status:** claimed" > .scratch/feat/issues/01-t.md; sleep 0.1
  }' > "$PWD.env"
  BASH_ENV="$PWD.env" write_page
  if ! shown | grep -q 'ticket .*/01-t.md ready-for-agent'; then fail "$1" "the write didn't miss the change:"$'\n'"$(shown)"; return; fi
  fire PostToolUse:Bash
  if [ -n "$said" ] || ! shown | grep -q 'ticket .*/01-t.md claimed'; then fail "$1" "$said"$'\n'"$(shown)"; else pass "$1"; fi
}
c_no_page() {
  local e; ticket .scratch/feat 01 claimed
  for e in PostToolUse:Edit UserPromptSubmit: Stop:; do fire "$e"; done
  if [ -e .scratch/.status ]; then fail "$1" "wrote $(ls -A .scratch/.status)"; return; fi
  write_page; rewrites "$1"
}
c_page_deleted() {
  write_page; ticket .scratch/feat 01 claimed; rm "$PAGE"
  fire PostToolUse:Edit; fire Stop:
  if [ -e "$PAGE" ]; then fail "$1" "the page is back"; return; fi
  write_page; rewrites "$1"
}
# The hook reads the path out of the event's JSON and hands it on to the board script.
c_odd_path() {
  local repo="$PWD.my répo"
  cp -r . "$repo" && cd "$repo" || return
  c_reaches "$1" PostToolUse:Edit "src/deep dir" 'ticket .*/01-t.md claimed First' ticket .scratch/feat 01 claimed First
}
c_worktree() {
  local main="$PWD" was; write_page; was="$(version)"
  git worktree add -q -b w ".claude/worktrees/w 1" && cd ".claude/worktrees/w 1" || return
  write_page; ticket .scratch/feat 01 claimed First; ticket "$main/.scratch/feat" 02 claimed Second
  fire PostToolUse:Edit "src/deep dir"
  if [ -n "$said" ] || ! shown | grep -qx 'ticket .*/01-t.md claimed First'; then fail "$1" "$said"$'\n'"$(shown)"
  elif [ "$was" != "$(version "$main/$PAGE")" ]; then fail "$1" "the main checkout's page was rewritten"
  else pass "$1"; fi
}
c_worktree_no_page() {
  local main="$PWD" was; write_page; was="$(version)"
  ticket .scratch/feat 01 claimed
  git worktree add -q -b w ".claude/worktrees/w 1" && cd ".claude/worktrees/w 1" || return
  ticket .scratch/feat 01 claimed; fire PostToolUse:Edit
  if [ -e .scratch/.status ] || [ "$was" != "$(version "$main/$PAGE")" ]; then fail "$1" "a page was written"; return; fi
  cd "$main" && rewrites "$1"
}
c_bad_input() {   # the hook runs in a repo it would act on, if it went by its own directory
  local was json gone; write_page; was="$(version)"
  ticket .scratch/feat 01 claimed
  mkdir "$PWD.gone"; gone="$(native "$PWD.gone")"; rmdir "$PWD.gone"
  for json in '' '{' 'not json' '[]' '{}' '{"cwd":' '{"cwd":"' '{"cwd":5}' '{"cwd":null}' '{"cwd":""}' "{\"cwd\":\"${gone//\\/\\\\}\"}"; do
    feed PostToolUse:Bash "$json"
    if [ -n "$said" ] || [ "$was" != "$(version)" ]; then fail "$1" "for '$json': $said, or a rewrite"; return; fi
  done
  rewrites "$1"
}
# Without a perl that works, the failure can't be recorded either.
c_no_perl() {
  local was bin="$PWD.bin"; write_page; was="$(cksum < "$PAGE")"
  ticket .scratch/feat 01 claimed; mkdir "$bin"
  printf '#!/usr/bin/env bash\necho ran > %q; echo noise; echo noise >&2; exit 3\n' "$bin/ran" > "$bin/perl"; chmod +x "$bin/perl"
  hook_path="$bin:$PATH" fire PostToolUse:Edit
  if [ ! -e "$bin/ran" ]; then fail "$1" "no rewrite was tried: $said"
  elif [ -n "$said" ] || [ "$was" != "$(cksum < "$PAGE")" ]; then fail "$1" "the page changed, or: $said"
  else rewrites "$1"; fi
}

# Runs that overlap. These cases run the hook from a copy of the plugin ($plugin) whose board
# script is a stand-in: it logs `start` and `end` to $PWD.log around what the case has it do,
# which is mostly to run the real one ($BOARD, exported as REAL_BOARD).
export REAL_BOARD="$BOARD"
plugin="" copies=0
stand_in() {   # stand_in <what the board script does, its exit code last>
  plugin="$PWD.plugin-$((copies += 1))"   # a new copy each time: bash reads a script as it runs it
  mkdir -p "$plugin/skills/ticket-board"; cp -r "$ROOT/hooks" "$ROOT/lib" "$plugin"
  export LOG="$PWD.log" GATE="$PWD.gate"; : > "$LOG"
  printf '%s\n' '#!/usr/bin/env bash' \
    'gate() { local n; for ((n = 0; n < 600; n++)); do [ ! -e "$GATE" ] || return 0; sleep 0.1; done; }' \
    'echo "start $$ $PPID" >> "$LOG"' "$1" 'code=$?; echo "end $$" >> "$LOG"; exit "$code"' > "$plugin/skills/ticket-board/board.sh"
}
starts() { grep -c '^start' "$LOG"; }
one_at_a_time() { awk '$1 == "start" { if (open) bad = 1; open = 1 } $1 == "end" { open = 0 } END { exit bad }' "$LOG"; }
soon() { local n; for ((n = 0; n < 300; n++)); do "$@" && return 0; sleep 0.1; done; return 1; }   # soon <command>: it succeeds within about 30 s
status_is() { shown | grep -q "ticket .*/$1-t.md $2 "; }   # status_is <nn> <status>: on the page
# fire_apart <n> <event:tool>: fires in a process of its own, which leaves what the hook said in $PWD.said-<n>.
fire_apart() { said=""; fire "$2"; printf '%s' "$said" > "$PWD.said-$1"; }
heard() {   # heard <n...>: adds what those runs said, once they have ended
  local n
  for n; do
    if [ -f "$PWD.said-$n" ]; then said+="$(< "$PWD.said-$n")"; else said+="[run $n never reported]"; fi
  done
}
# settled <name> [dir...]: once every run has ended, none has said anything or left a working file
# behind, here or in the other worktrees given.
settled() {
  local name="$1" dir files; shift
  if [ -n "$said" ]; then fail "$name" "$said"; return; fi
  for dir in . "$@"; do
    files="$(ls -A "$dir/.scratch/.status" | tr '\n' ' ')"
    if [ "$files" != ".gitignore index.html version.js watch " ]; then fail "$name" "files beside the page: $files"; return; fi
  done
  pass "$name"
}
# began <word>: waits for that line in the log, or fails the case named $name.
began() { soon grep -q "^$1" "$LOG" || { fail "$name" "no rewrite began: '$1' is not in the log"; return 1; }; }
gone() { ! kill -0 "$1" 2>/dev/null; }   # gone <pid>
# In a process that has loaded this module, perl says `waiting` in $LOG and waits for the gate:
# as it starts, with -MWaits=start, or with -MWaits=rename before each rename, which the board
# script does once its files are written.
mkdir "$tmp/lib"; export WAITS_LIB="$tmp/lib"
echo 'package Waits;
  sub wait_here {
    if (open my $log, ">>", $ENV{LOG}) { print $log "waiting\n"; close $log }
    for (1 .. 600) { last if -e $ENV{GATE}; select undef, undef, undef, 0.1 }
  }
  sub import {
    return wait_here() if $_[1] eq "start";
    *CORE::GLOBAL::rename = sub { wait_here(); CORE::rename($_[0], $_[1]) };
  }
  1;' > "$tmp/lib/Waits.pm"
# With -MRefused, the version file can't be replaced.
echo 'package Refused;
  sub import {
    *CORE::GLOBAL::rename = sub {
      if ($_[1] =~ /version\.js$/) { $! = 13; return 0 }
      CORE::rename($_[0], $_[1]);
    };
  }
  1;' > "$tmp/lib/Refused.pm"

# A rewrite that fails. What the version file says of it is a script the page runs: that the
# page understands it is for tests/page-check.sh, which has this hook fail in front of an open tab.
VERSION_FILE=.scratch/.status/version.js
marks() { grep -c 'failed = true' "$VERSION_FILE"; }   # how many times the version file says so
FAILS='echo noise; echo noise >&2; (exit 3)'
# kept <name> <page's checksum>: a failed rewrite left the page as it was, was recorded once beside
# the page's own version, and was silent.
kept() {
  if [ "$(cksum < "$PAGE")" != "$2" ]; then fail "$1" "the page changed"
  elif [ "$(marks)" != 1 ]; then fail "$1" "the failure is recorded $(marks) times, 1 expected: $(< "$VERSION_FILE")"
  elif [ "$(version "$VERSION_FILE")" != "$(version)" ]; then fail "$1" "the version file lost the page's version: $(< "$VERSION_FILE")"
  elif [ -n "$said" ]; then fail "$1" "$said"
  else return 0; fi
  return 1
}
c_fails() {   # c_fails <name> <hook|hand>: what makes the good write that follows
  local was; write_page; was="$(cksum < "$PAGE")"; stand_in "$FAILS"
  ticket .scratch/feat 01 claimed; fire PostToolUse:Edit
  if [ "$(starts)" != 1 ]; then fail "$1" "$(starts) rewrites began, 1 expected"; return; fi
  kept "$1" "$was" || return
  fire Stop:
  if [ "$(starts)" != 2 ]; then fail "$1" "the next check didn't try again"; return; fi
  kept "$1" "$was" || return
  if [ "$2" = hand ]; then write_page; else stand_in 'bash "$REAL_BOARD" "$@"'; fire Stop:; fi
  if ! status_is 01 claimed; then fail "$1" "no good write followed"
  elif [ "$(marks)" != 0 ]; then fail "$1" "the good write didn't clear the failure: $(< "$VERSION_FILE")"
  else settled "$1"; fi
}
# The page is replaced and then the version file can't be: an open tab has to hear of that too, and
# the next check has to try again, though nothing under .scratch/ has changed since.
c_fails_version() {
  local was; write_page; was="$(version "$VERSION_FILE")"
  stand_in 'PERL5LIB="$WAITS_LIB" PERL5OPT=-MRefused bash "$REAL_BOARD" "$@"'
  ticket .scratch/feat 01 claimed; fire PostToolUse:Edit
  if ! status_is 01 claimed || [ "$was" != "$(version "$VERSION_FILE")" ]; then fail "$1" "setup: the page wasn't replaced alone: $said"
  elif [ "$(marks)" != 1 ]; then fail "$1" "the failure is recorded $(marks) times, 1 expected: $(< "$VERSION_FILE")"
  else
    stand_in 'bash "$REAL_BOARD" "$@"'; fire Stop:
    if [ "$(starts)" != 1 ]; then fail "$1" "the next check didn't try again"
    elif [ "$(marks)" != 0 ] || [ "$(version "$VERSION_FILE")" != "$(version)" ]; then fail "$1" "the good write didn't mend the version file: $(< "$VERSION_FILE")"
    else settled "$1"; fi
  fi
}
# The page has every change by the time the rewrite fails, as when a run by hand overtook it. A
# failure recorded now would stay until the next change, since nothing is left to rewrite.
c_fails_overtaken() {
  write_page; stand_in 'bash "$REAL_BOARD" "$@"; (exit 3)'
  ticket .scratch/feat 01 claimed; fire PostToolUse:Edit
  if [ "$(starts)" != 1 ] || ! status_is 01 claimed; then fail "$1" "$(starts) rewrites began, 1 expected, or the change isn't on the page"
  elif [ "$(marks)" != 0 ]; then fail "$1" "a page that is up to date says its update failed"
  else settled "$1"; fi
}
c_fails_unwritable() {
  local was dir=.scratch/.status f; write_page; was="$(cat "$dir"/* "$dir/.gitignore" | cksum)"
  ticket .scratch/feat 01 claimed
  chmod a-w "$dir"/* "$dir/.gitignore" "$dir"
  for f in "$dir"/* "$dir/.gitignore"; do
    if (: >> "$f") 2>/dev/null; then chmod -R u+w "$dir"; fail "$1" "setup: $f can still be written"; return; fi
  done
  # The hook starts perl to look and to rewrite, and only the rewrite locks: a perl that says
  # which it was asked for shows that one was tried.
  local bin="$PWD.bin"; mkdir "$bin"
  printf '#!/usr/bin/env bash\n[[ $1 != -MFcntl=* ]] || echo ran > %q; exec %q "$@"\n' "$bin/ran" "$(command -v perl)" > "$bin/perl"; chmod +x "$bin/perl"
  hook_path="$bin:$PATH" fire PostToolUse:Edit
  chmod -R u+w "$dir"
  if [ ! -e "$bin/ran" ]; then fail "$1" "no rewrite was tried: $said"
  elif [ -n "$said" ] || [ "$was" != "$(cat "$dir"/* "$dir/.gitignore" | cksum)" ]; then fail "$1" "something was written, or: $said"
  else rewrites "$1"; fi
}

# At most 3 rewrites for ten runs: the one that was going, one for what changed during it, and
# one by a run that looked before a rewrite ended and began its own after.
c_burst() {
  local i n; write_page; stand_in 'bash "$REAL_BOARD" "$@"'
  for i in 01 02 03 04 05 06 07 08 09 10; do ticket .scratch/feat "$i" claimed "Burst $i"; done
  for i in 1 2 3 4 5 6 7 8 9 10; do fire_apart "$i" PostToolUse:Write & done; wait; heard 1 2 3 4 5 6 7 8 9 10
  n="$(shown | grep -c 'ticket .* claimed Burst')"
  if [ "$n" != 10 ]; then fail "$1" "$n of the ten changes are on the page"$'\n'"$(shown)"
  elif [ "$(starts)" -gt 3 ]; then fail "$1" "$(starts) rewrites, at most 3 expected"
  elif ! one_at_a_time; then fail "$1" "rewrites overlapped: $(< "$LOG")"
  else settled "$1"; fi
}
c_last_lands() {
  local first; write_page; stand_in 'bash "$REAL_BOARD" "$@" && gate'
  ticket .scratch/feat 01 claimed; fire_apart 1 PostToolUse:Edit & first=$!
  if ! soon status_is 01 claimed; then fail "$1" "the first rewrite never came"; return; fi
  ticket .scratch/feat 02 claimed; fire PostToolUse:Edit
  if [ "$(starts)" != 1 ] || ! kill -0 "$first" || status_is 02 claimed; then fail "$1" "the second run didn't leave it to the first: $(< "$LOG")"; return; fi
  if [ "$(marks)" != 0 ]; then fail "$1" "the second run recorded a failure"; return; fi
  : > "$GATE"; wait "$first"; heard 1
  if ! status_is 02 claimed; then fail "$1" "the change made during the rewrite is missing:"$'\n'"$(shown)"
  elif [ "$(starts)" != 2 ]; then fail "$1" "$(starts) rewrites, 2 expected"
  else settled "$1"; fi
}
# Each rewrite here is followed by another change. The stated limit is 5 rewrites a run.
c_limit() {
  write_page; stand_in 'bash "$REAL_BOARD" "$@"; echo "more $$" >> .scratch/feat/spec.md; [ "$(grep -c start "$LOG")" -lt 20 ]'
  ticket .scratch/feat 01 claimed; fire PostToolUse:Edit
  if [ "$(starts)" != 5 ]; then fail "$1" "$(starts) rewrites in one run, 5 expected"; return; fi
  local last; last="$(tail -1 .scratch/feat/spec.md)"
  if shown | grep -q "$last"; then fail "$1" "no change was left for the next event"; return; fi
  stand_in 'bash "$REAL_BOARD" "$@"'; fire PostToolUse:Edit
  if ! shown | grep -q "$last"; then fail "$1" "the next event didn't carry on"; else settled "$1"; fi
}
# Everything of a run is killed but its rewrite, which has read the ticket and is slow to finish.
# Two runs then come at once, for a newer change.
c_killed() {
  local name="$1" run rewrite holder; write_page
  stand_in 'PERL5LIB="$WAITS_LIB" PERL5OPT=-MWaits=start bash "$REAL_BOARD" "$@"'
  ticket .scratch/feat 01 claimed
  set -m; fire_apart 1 PostToolUse:Edit & run=$!; set +m
  began waiting || return
  fire Stop:
  if [ "$(starts)" != 1 ]; then fail "$1" "a live run's claim was taken"; return; fi
  read -r _ rewrite holder < "$LOG"
  kill -KILL -- "-$run"; kill -KILL "$holder"; wait "$run" 2>/dev/null
  ticket .scratch/feat 01 resolved; stand_in 'sleep 1; bash "$REAL_BOARD" "$@"'
  fire_apart 2 Stop: & fire_apart 3 Stop: & wait; heard 2 3
  if ! status_is 01 resolved; then fail "$1" "the dead run still blocks the others: $(< "$LOG")"; return; fi
  if [ "$(starts)" -gt 2 ] || ! one_at_a_time; then fail "$1" "both took the claim: $(< "$LOG")"; return; fi
  if gone "$rewrite"; then fail "$1" "the dead run's rewrite didn't live on"; return; fi
  : > "$GATE"
  if ! soon gone "$rewrite"; then fail "$1" "the dead run's rewrite never ended"
  elif ! status_is 01 resolved; then fail "$1" "the dead run's rewrite put an older page back"
  else settled "$1"; fi
}
# Hangs, with a child that TERM stops, and itself deaf to TERM.
HANGS='sleep 300 & echo "$!" >> "$LOG.pids"; echo "$$" >> "$LOG.pids"; trap "" TERM; echo hanging >> "$LOG"; sleep 300'
c_hangs() {
  local was pid SECONDS=0; write_page; was="$(cksum < "$PAGE")"; stand_in "$HANGS"
  ticket .scratch/feat 01 claimed; BOARD_REFRESH_GIVE_UP=10 fire PostToolUse:Edit
  if [ "$SECONDS" -gt 120 ]; then fail "$1" "it took $SECONDS s to give up"; return; fi
  if [ "$(starts)" != 1 ]; then fail "$1" "$(starts) rewrites began, 1 expected"; return; fi
  kept "$1" "$was" || return
  while read -r pid; do
    soon gone "$pid" || { fail "$1" "process $pid is still running"; return; }
  done < "$LOG.pids"
  stand_in 'bash "$REAL_BOARD" "$@"'; fire Stop:
  if ! status_is 01 claimed; then fail "$1" "the next check didn't rewrite"
  elif [ "$(marks)" != 0 ]; then fail "$1" "the next check didn't clear the failure"
  else settled "$1"; fi
}
c_hangs_killed() {
  local name="$1" run pid; write_page; stand_in "$HANGS"
  ticket .scratch/feat 01 claimed
  set -m; BOARD_REFRESH_GIVE_UP=10 fire_apart 1 PostToolUse:Edit & run=$!; set +m
  began hanging || return
  kill -KILL -- "-$run"; wait "$run" 2>/dev/null
  while read -r pid; do
    soon gone "$pid" || { fail "$1" "process $pid is still running"; return; }
  done < "$LOG.pids"
  if ! soon grep -q 'failed = true' "$VERSION_FILE"; then fail "$1" "the failure isn't recorded"; return; fi
  stand_in 'bash "$REAL_BOARD" "$@"'
  next_lands() { fire Stop:; status_is 01 claimed; }
  if ! soon next_lands; then fail "$1" "the next check didn't rewrite"; else settled "$1"; fi
}
c_hangs_midway() {
  local was; write_page; was="$(version)"; stand_in 'bash "$REAL_BOARD" "$@"'
  ticket .scratch/feat 01 claimed
  PERL5LIB="$WAITS_LIB" PERL5OPT=-MWaits=rename BOARD_REFRESH_GIVE_UP=30 fire PostToolUse:Edit
  if ! grep -q waiting "$LOG" || [ "$was" != "$(version)" ]; then fail "$1" "the rewrite didn't hang with its files written: $(< "$LOG")"
  else settled "$1"; fi
}
c_by_hand_slow() {
  local name="$1" run; write_page; stand_in 'bash "$REAL_BOARD" "$@"'
  PERL5LIB="$WAITS_LIB" PERL5OPT=-MWaits=start bash "$BOARD" --html --no-open >/dev/null & run=$!
  began waiting || return
  ticket .scratch/feat 01 claimed; fire PostToolUse:Edit
  if gone "$run" || ! status_is 01 claimed; then fail "$1" "the hook waited for the run by hand, or its page isn't there"; return; fi
  : > "$GATE"
  if ! wait "$run"; then fail "$1" "the run by hand failed"
  elif ! status_is 01 claimed; then fail "$1" "the run by hand put an older page back"
  else settled "$1"; fi
}
c_by_hand() {
  local name="$1" run out; write_page; stand_in 'bash "$REAL_BOARD" "$@"'
  ticket .scratch/feat 01 claimed
  PERL5LIB="$WAITS_LIB" PERL5OPT=-MWaits=rename fire_apart 1 PostToolUse:Edit & run=$!
  began waiting || return
  ticket .scratch/feat 02 claimed
  out="$(bash "$BOARD" --html --no-open 2>&1)" || { fail "$1" "the run by hand failed: $out"; return; }
  if ! kill -0 "$run" || ! status_is 02 claimed; then fail "$1" "the run by hand waited, or its page isn't there"; return; fi
  : > "$GATE"; wait "$run"; heard 1
  if ! status_is 02 claimed; then fail "$1" "the page went back to an older state:"$'\n'"$(shown)"; else settled "$1"; fi
}
c_two_worktrees() {
  local name="$1" main="$PWD" run; write_page
  git worktree add -q -b w "$PWD.w" && cd "$PWD.w" && write_page && cd "$main" || return
  stand_in '[[ $PWD == *.w ]] || gate; bash "$REAL_BOARD" "$@"'
  ticket .scratch/feat 01 claimed; ticket "$PWD.w/.scratch/feat" 02 claimed
  fire_apart 1 PostToolUse:Edit & run=$!
  began start || return
  cd "$main.w" && fire PostToolUse:Edit
  if ! kill -0 "$run" || ! status_is 02 claimed; then fail "$1" "the worktree waited for the main checkout: $said"; return; fi
  : > "$GATE"; wait "$run"; cd "$main"; heard 1
  if ! status_is 01 claimed; then fail "$1" "the main checkout wasn't rewritten"; else settled "$1" "$main.w"; fi
}

reaches "change: a ticket's status" PostToolUse:Edit . 'ticket .*/01-t.md claimed First' ticket .scratch/feat 01 claimed First
reaches "change: a ticket added" PostToolUse:Write . 'ticket .*/03-t.md ready-for-agent Third' ticket .scratch/feat 03 ready-for-agent Third
reaches "change: a ticket renamed, its new name" PostToolUse:Bash . 'ticket .*/02-new.md .*' mv .scratch/feat/issues/02-t.md .scratch/feat/issues/02-new.md
reaches "change: a ticket renamed, its old name" PostToolUse:Bash . '!ticket .*/02-t.md .*' mv .scratch/feat/issues/02-t.md .scratch/feat/issues/02-new.md
reaches "change: a ticket deleted" PostToolUse:Bash . '!ticket .*/02-t.md .*' rm .scratch/feat/issues/02-t.md
reaches "change: a Spec" PostToolUse:Edit . 'text .*/spec.md # New spec ' spec '# New spec' .scratch/feat/spec.md
reaches "change: a map" PostToolUse:Edit . 'text .*/map.md # New map ' spec '# New map' .scratch/map/map.md
reaches "change: a new Feature" PostToolUse:Write . 'feature fresh' ticket .scratch/fresh 01 ready-for-agent
reaches "change: a Feature deleted" PostToolUse:Bash . '!feature map' rm -r .scratch/map
reaches "change: an older file copied over a ticket, its time kept" PostToolUse:PowerShell . 'ticket .*/01-t.md resolved Old' old_copy

for e in Write Edit MultiEdit NotebookEdit Bash PowerShell; do
  reaches "event: after $e" "PostToolUse:$e" . 'ticket .*/01-t.md claimed First' ticket .scratch/feat 01 claimed First
done
reaches "event: a prompt" UserPromptSubmit: . 'ticket .*/01-t.md claimed First' ticket .scratch/feat 01 claimed First
reaches "event: the end of a turn" Stop: . 'ticket .*/01-t.md claimed First' ticket .scratch/feat 01 claimed First
reaches "event: from a subdirectory" PostToolUse:Bash "src/deep dir" 'ticket .*/01-t.md claimed First' ticket .scratch/feat 01 claimed First
queue "event: a repo whose path holds a space and a non-ASCII character" c_odd_path
queue "event: from a worktree, whose own page is rewritten" c_worktree
queue "event: a worktree with no page is left alone, and so is the main checkout's page" c_worktree_no_page

# Components: `app`, and `group/libs/core` further down, each there before the page is written.
# The page's paths are from the repo's root.
components() {
  ticket app/.scratch/pay 01 ready-for-agent Pay; ticket app/.scratch/pay 02 ready-for-agent Refund
  ticket group/libs/core/.scratch/pay 01 ready-for-agent Core; echo '# Core spec' > group/libs/core/.scratch/pay/spec.md
}
c_component() { components; c_reaches "$@"; }
in_component() { queue "$1" c_component "${@:2}"; }

in_component "component: a ticket's status" PostToolUse:Edit . 'ticket app/.*/01-t.md claimed Pay' ticket app/.scratch/pay 01 claimed Pay
in_component "component: a ticket added, further down" PostToolUse:Write . 'ticket group/libs/core/.*/02-t.md claimed More' ticket group/libs/core/.scratch/pay 02 claimed More
in_component "component: a ticket renamed" PostToolUse:Bash . 'ticket app/.*/02-new.md .*' mv app/.scratch/pay/issues/02-t.md app/.scratch/pay/issues/02-new.md
in_component "component: a ticket deleted" PostToolUse:Bash . '!ticket app/.*/02-t.md .*' rm app/.scratch/pay/issues/02-t.md
in_component "component: a Spec" PostToolUse:Edit . 'text group/.*/spec.md # New spec ' spec '# New spec' group/libs/core/.scratch/pay/spec.md
in_component "component: a map added" PostToolUse:Write . 'text app/.*/map.md # New map ' spec '# New map' app/.scratch/pay/map.md
in_component "component: a new Feature" PostToolUse:Write . 'feature app/fresh' ticket app/.scratch/fresh 01 ready-for-agent
in_component "component: its .scratch/ deleted" PostToolUse:Bash . '!feature app/pay' rm -r app/.scratch
in_component "component: a folder above it renamed" PostToolUse:Bash . 'feature grouped/libs/core/pay' mv group grouped
in_component "component: from a session inside it" PostToolUse:Bash "group/libs/core" 'ticket app/.*/01-t.md claimed Pay' ticket app/.scratch/pay 01 claimed Pay

# What appears after the page is written. `group/empty` is a directory that was there all along.
later() { mkdir -p group/empty; c_reaches "$@"; }
new() { queue "$1" later "${@:2}"; }
first_ticket() { ticket "$1/.scratch/fresh" 01 ready-for-agent Fresh; }
# The hook looks between the .scratch/ appearing and its first ticket.
scratch_first() { mkdir -p late/.scratch/fresh; fire Stop:; ticket late/.scratch/fresh 01 ready-for-agent Fresh; }
# Looked once already, so that the page has been checked against what was there.
looked_first() { fire Stop:; first_ticket group/empty; }
moved_in() { ticket "$PWD.away/.scratch/old" 01 ready-for-agent Old; sleep 0.2; write_page; mv "$PWD.away" group/came; }

new "new: a Component's first ticket" PostToolUse:Write . 'feature brand/fresh' first_ticket brand
new "new: a Component several new folders down" PostToolUse:Bash . 'feature a/b/c/fresh' first_ticket a/b/c
new "new: in a folder that was there, empty" PostToolUse:Write . 'feature group/empty/fresh' first_ticket group/empty
new "new: in a folder of source, after a look that found nothing" Stop: . 'feature group/empty/fresh' looked_first
new "new: a .scratch/ that a look saw before its first ticket" PostToolUse:Write . 'feature late/fresh' scratch_first
new "new: a folder moved in with tickets older than the page" PostToolUse:Bash . 'feature group/came/old' moved_in

# What isn't searched: an ignored folder, a repo of its own, a worktree and installed
# dependencies. A change there rewrites nothing, whether the folder was there before the page was
# written or came after.
unsearched() {
  local d
  for d in out nested node_modules/dep .claude/worktrees/w; do ticket "$d/.scratch/copy" 01 ready-for-agent Copy; done
}
hidden() { echo 'out/' > .gitignore; git init -q nested; git worktree add -q -b w .claude/worktrees/w; unsearched; }
change_hidden() {
  local d
  for d in out nested node_modules/dep .claude/worktrees/w; do
    ticket "$d/.scratch/copy" 01 claimed Copy; ticket "$d/.scratch/more" 02 ready-for-agent
  done
}
c_quiet() {   # c_quiet <name> <there before the page | came after it>
  local was
  echo 'out/' > .gitignore
  if [ "$2" = before ]; then hidden; write_page; was="$(version)"; change_hidden
  else write_page; was="$(version)"; hidden; rm .gitignore; echo 'out/' > .gitignore; change_hidden; fi
  fire PostToolUse:Bash; fire Stop:
  if [ "$was" != "$(version)" ]; then fail "$1" "rewritten: $said"$'\n'"$(shown)"; else rewrites "$1"; fi
}
queue "quiet: ignored, nested, worktree and dependency folders there before the page" c_quiet before
queue "quiet: such folders made after the page" c_quiet after
c_ignore_patterns() {
  local was; echo 'app/' > .gitignore; components; write_page
  if shown | grep -q 'feature app/pay'; then fail "$1" "setup: the ignored Component is on the page"; return; fi
  : > .gitignore; fire PostToolUse:Edit
  if ! shown | grep -q 'feature app/pay'; then fail "$1" "a Component no longer ignored didn't reach the page: $said"; return; fi
  echo 'app/' > .gitignore; was="$(version)"; fire Stop:; was="$(version)"
  ticket app/.scratch/pay 01 claimed Pay; fire PostToolUse:Edit
  if [ "$was" != "$(version)" ]; then fail "$1" "a change in a Component ignored since rewrote the page"; else rewrites "$1"; fi
}
queue "quiet: a change to the ignore patterns is followed both ways" c_ignore_patterns
# The ignore file is above the folder it ignores, which nothing else changes.
c_ignore_deleted() {
  mkdir -p group/libs; echo code > group/libs/kept.ts; echo 'libs/core/' > group/.gitignore; components; write_page
  rm group/.gitignore; fire PostToolUse:Bash
  if [ -n "$said" ] || ! shown | grep -qx 'feature group/libs/core/pay'; then fail "$1" "$said"$'\n'"$(shown)"; else rewrites "$1"; fi
}
queue "new: a Component no longer ignored once the ignore file is deleted" c_ignore_deleted
c_old_page() {   # a page written before the list was kept
  components; write_page; rm .scratch/.status/watch
  ticket app/.scratch/pay 01 claimed Pay; fire PostToolUse:Edit
  if ! shown | grep -qx 'ticket app/.*/01-t.md claimed Pay'; then fail "$1" "$said"$'\n'"$(shown)"; else rewrites "$1"; fi
}
queue "component: a page with no list beside it" c_old_page
c_component_fails() {
  local was; components; write_page; was="$(cksum < "$PAGE")"; stand_in "$FAILS"
  first_ticket brand; fire PostToolUse:Write
  if [ "$(starts)" != 1 ]; then fail "$1" "$(starts) rewrites began, 1 expected"; return; fi
  kept "$1" "$was" || return
  stand_in 'bash "$REAL_BOARD" "$@"'; fire Stop:
  if ! shown | grep -qx 'feature brand/fresh'; then fail "$1" "the next check didn't try again"
  elif [ "$(marks)" != 0 ]; then fail "$1" "the good write didn't clear the failure"
  else settled "$1"; fi
}
queue "failure: of a new Component's rewrite, recorded and tried again" c_component_fails
c_unchanged_components() {
  local was; components; write_page; was="$(version)"
  fire Stop:; echo more >> "src/deep dir/app.ts"; echo new > src/new.ts; fire PostToolUse:Write; fire Stop:
  if [ "$was" != "$(version)" ]; then fail "$1" "rewritten with no ticket changed"; else rewrites "$1"; fi
}
queue "unchanged: Components and new source files rewrite nothing" c_unchanged_components

queue "unchanged: the page isn't rewritten" c_unchanged
queue "unchanged: a file outside .scratch/ or beside the page doesn't count" c_unchanged_elsewhere
queue "during: a change made while a write was reading is picked up by the next check" c_during

queue "overlap: ten runs after ten changes share a few rewrites" c_burst
queue "overlap: a change made during a rewrite lands with no further event" c_last_lands
queue "overlap: changes that keep coming don't keep a run going" c_limit
queue "overlap: a killed run's claim is free, for one of two runs" c_killed
queue "overlap: a rewrite that hangs is given up on, with all it started" c_hangs
queue "overlap: a rewrite that hangs is given up on after its hook was killed too" c_hangs_killed
queue "overlap: a rewrite given up on midway leaves no files behind" c_hangs_midway
queue "overlap: a slow run by hand doesn't put an older page back" c_by_hand_slow
queue "overlap: a run by hand neither waits nor is undone" c_by_hand
queue "overlap: two worktrees rewrite independently" c_two_worktrees

queue "off: no page, nothing is written" c_no_page
queue "off: a deleted page isn't written again" c_page_deleted
queue "bad input: malformed, empty or no longer there, nothing happens" c_bad_input

queue "failure: recorded beside the same page, tried again by the next check, cleared by a good rewrite" c_fails hook
queue "failure: cleared by a good run by hand" c_fails hand
queue "failure: of the version file alone, once the page is replaced" c_fails_version
queue "failure: not recorded when the page is up to date all the same" c_fails_overtaken
queue "failure: nothing beside the page can be written, silently" c_fails_unwritable
queue "failure: no perl that works, silently" c_no_perl

if [ "$ran" = 0 ]; then echo "no case matches any of: ${FILTERS[*]-}"; exit 1; fi
if [ "$JOBS" -gt 1 ]; then
  wait
  for ((k = 1; k <= ran; k++)); do report "$k"; done
fi
if [ -e "$tmp/opened" ]; then echo "FAIL - an opener ran: $(< "$tmp/opened")"; failed=1; fi
[ "$failed" = 0 ] && echo "all passed ($ran cases)" || { echo "FAILED"; exit 1; }
