#!/usr/bin/env bash
# Covers: hooks/board-refresh.sh hooks/hooks.json skills/ticket-board/ lib/tickets.sh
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
  out="$(cd "${3:-.}" && printf '%s' "$2" | PATH="${hook_path:-$PATH}" CLAUDE_PLUGIN_ROOT="$ROOT" bash -c "${COMMANDS[$1]}" 2>&1; echo "exit ${PIPESTATUS[1]}")"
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
c_rewrite_fails() {
  local was bin="$PWD.bin"; write_page; was="$(cksum < "$PAGE")"
  ticket .scratch/feat 01 claimed; mkdir "$bin"
  printf '#!/usr/bin/env bash\necho ran > %q; echo noise; echo noise >&2; exit 3\n' "$bin/ran" > "$bin/perl"; chmod +x "$bin/perl"
  hook_path="$bin:$PATH" fire PostToolUse:Edit
  if [ ! -e "$bin/ran" ]; then fail "$1" "no rewrite was tried: $said"
  elif [ -n "$said" ] || [ "$was" != "$(cksum < "$PAGE")" ]; then fail "$1" "the page changed, or: $said"
  else rewrites "$1"; fi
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
queue "event: from a worktree, whose own page is rewritten" c_worktree
queue "event: a worktree with no page is left alone, and so is the main checkout's page" c_worktree_no_page

queue "unchanged: the page isn't rewritten" c_unchanged
queue "unchanged: a file outside .scratch/ or beside the page doesn't count" c_unchanged_elsewhere
queue "during: a change made while a write was reading is picked up by the next check" c_during

queue "off: no page, nothing is written" c_no_page
queue "off: a deleted page isn't written again" c_page_deleted
queue "bad input: malformed, empty or no longer there, nothing happens" c_bad_input
queue "bad input: a rewrite that fails keeps the page, silently" c_rewrite_fails

if [ "$ran" = 0 ]; then echo "no case matches any of: ${FILTERS[*]-}"; exit 1; fi
if [ "$JOBS" -gt 1 ]; then
  wait
  for ((k = 1; k <= ran; k++)); do report "$k"; done
fi
if [ -e "$tmp/opened" ]; then echo "FAIL - an opener ran: $(< "$tmp/opened")"; failed=1; fi
[ "$failed" = 0 ] && echo "all passed ($ran cases)" || { echo "FAILED"; exit 1; }
