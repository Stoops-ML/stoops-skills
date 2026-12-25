#!/usr/bin/env bash
# Keeps the Ticket board's page up to date: a background (`async`) hook that runs
# after each tool that can change files, when the user sends a prompt and when
# Claude finishes a turn, and rewrites the page when the tickets have changed.
#
# Active only in a repo (or worktree) that has a page, written by /ticket-board
# --html; deleting the page turns it off. The repo is found from the `cwd` in the
# event's JSON on stdin, not from the directory the hook runs in.
#
# Only the board script writes the page or knows what is in it. It sets the page's
# modification time to the moment it began reading, so anything under .scratch/
# that changed after that moment may not be on the page yet.
#
# Always silent, and always exits 0: text from a prompt hook would go into Claude's
# context, and a board that is behind must never disturb the work.
# It runs often, and process starts are slow on Windows, so it starts none when there
# is no page and one when nothing has changed.
#
# One rewrite at a time per repo: a run that finds one going stops, and the run that is
# rewriting looks again once it has let go, so a change made meanwhile isn't lost.

exec >/dev/null 2>&1
trap 'exit 0' EXIT
board="${BASH_SOURCE[0]%/*}/../skills/ticket-board/board.sh"   # hooks.json gives an absolute path

# The event's own cwd: a `"cwd"` inside one of its strings has its quotes escaped.
# Read by size, since bash reads a pipe byte by byte up to a delimiter: 11 s for a 1 MB event.
IFS= read -r -N 10000000 event
cwd='^[[:space:]]*:[[:space:]]*"(([^"\\]|\\.)+)"'
[[ ${event#*\"cwd\"} =~ $cwd ]] || exit
printf -v dir %b "${BASH_REMATCH[1]}"   # undoes the JSON escapes Claude Code writes: not `\/`, which it doesn't
cd -P -- "$dir" || exit

# The nearest directory up from there with a .git, which is a file in a worktree.
root="${PWD%/}"
until [ -e "$root/.git" ]; do
  [ -n "$root" ] || exit
  root="${root%/*}"
done
cd "$root/" || exit
page=.scratch/.status/index.html
[ -f "$page" ] || exit

# Directories count too: they change when a file in them is added, renamed or deleted. This
# compares the time of the last change of any kind (ctime), since a file copied over another
# can bring an old modification time with it. Three levels reach a feature's issues/*.md.
find_changed=(find -L .scratch -maxdepth 3 -path .scratch/.status -prune -o \( -type d -o -name '*.md' \) -cnewer "$page" -print)
changed() { [ -n "$("${find_changed[@]}")" ]; }

# A rewrite takes about 3 s. One still going after this many seconds has hung: it is stopped
# with everything it started. (The variable is for the tests.)
give_up="${BOARD_REFRESH_GIVE_UP:-60}"

# rewrite: runs the board script, unless another run is. Fails when it didn't rewrite the page.
# The claim is a lock on a file that is always beside the page, so it leaves nothing behind.
# The system drops it when the process holding it ends, however it ends: a dead run's claim
# is free at once, and a live run's is never taken, however slow.
# Rewrites can still overlap: with a run of the board script by hand, when only the process
# holding the claim was killed, or on a filesystem with no locks. The board script allows for
# that: it replaces the page in one step, and never with an older one.
# The process holding the claim leaves the hook's process group, so that it still times the
# rewrite when the hook is killed. The board script gets a group of its own, so that all of it
# can be stopped: first by TERM, so that it removes its unfinished files, then after 2 s by KILL.
# A rewrite that failed or was given up on is recorded in the version file, for an open tab to
# show; the next good write replaces that file. The record is a line added to the file as it was
# opened before looking for changes: one that a good write has replaced since gets no record, and
# with nothing left to rewrite there is none either, since no later check would clear it.
rewrite() {
  perl -MFcntl=:flock -MPOSIX=:sys_wait_h -e '
    my ($claim_file, $version_file, $give_up, $find_words) = splice @ARGV, 0, 4;
    my @find_changed = splice @ARGV, 0, $find_words;
    my @board = @ARGV;
    sub failed {
      if (open my $version, "+>>", $version_file) {
        seek $version, 0, 0;
        my $recorded = grep /failed = true/, <$version>;
        my $changed;
        if (open my $found, "-|", @find_changed) { $changed = <$found> }
        print $version "(window.boardLatest = window.boardLatest || {}).failed = true;\n" if defined $changed && !$recorded;
        close $version;
      }
      exit 1;
    }
    setpgrp;
    open my $claim, ">>", $claim_file or failed();   # closed in the board script, which so never holds it
    flock $claim, LOCK_EX | LOCK_NB or !$!{EWOULDBLOCK} or exit 1;
    defined(my $group = fork) or failed();
    if (!$group) { setpgrp; exec @board or exit 1 }
    my $stop = sub {
      $SIG{$_} = "IGNORE" for qw(ALRM HUP INT TERM);
      kill TERM => -$group;
      for (1 .. 20) {
        waitpid $group, WNOHANG;
        kill 0 => -$group or failed();
        select undef, undef, undef, 0.1;
      }
      kill KILL => -$group;
      failed();
    };
    $SIG{$_} = $stop for qw(ALRM HUP INT TERM);
    alarm $give_up;
    waitpid $group, 0;
    my $code = $?;
    alarm 0;
    failed() if $code;
  ' .scratch/.status/.gitignore .scratch/.status/version.js "$give_up" "${#find_changed[@]}" "${find_changed[@]}" \
    bash --noprofile --norc "$board" --html --no-open </dev/null
}

# It looks again only after letting go: a change whose own run stopped at the claim was made
# before that, so this sees it. At most 5 rewrites, so that changes that keep coming can't
# keep one run going for ever; the next event carries on. After a failure the next event
# tries again too.
for ((n = 0; n < 5; n++)); do
  changed && rewrite || break
done
