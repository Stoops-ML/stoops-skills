#!/usr/bin/env bash
# When the Ticket board's page is behind the tickets, and how it is rewritten. The refresh
# hook (hooks/board-refresh.sh) and a watcher follow these same rules, so that two never
# rewrite at once and a failure shows the same way. Sourced, never run.
# changed and rewrite work on the page of the current directory, which is the repo's root and
# has one. Source this by an absolute path when changing directory afterwards, since the board
# script is found from it. Sourcing starts no process, changed one, and rewrite prints nothing.
#
# Only the board script writes the page or knows what is in it. It sets the page's
# modification time to the moment it began reading, so anything under a .scratch/,
# the root's or a Component's, that changed after that moment may not be on the page
# yet. What is looked at, and how, is in lib/board-changes.pl.

page=.scratch/.status/index.html
board="${BASH_SOURCE[0]%/*}/../skills/ticket-board/board.sh"
changes="${BASH_SOURCE[0]%/*}/board-changes.pl"

changed() { perl "$changes" </dev/null >/dev/null 2>&1; }

# A rewrite takes about 3 s. One still going after this many seconds has hung: it is stopped
# with everything it started. (The variable is for the tests.)
give_up="${BOARD_REFRESH_GIVE_UP:-60}"

# What rewrite returns when the tickets changed again while it ran.
rewrite_again=3

# rewrite: runs the board script, unless another run is. Fails when it didn't rewrite the page.
# Once the board script has rewritten the page and the claim is let go, it looks again itself, as
# changed does but with no process start of its own, and returns 3 when something changed
# meanwhile, so that the caller rewrites again without looking first (rewrite_again).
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
    my ($claim_file, $version_file, $give_up, $again, $changes, @board) = @ARGV;
    # board_changed, as the hook runs it: loaded into this process, so that looking again starts none.
    open my $source, "<:raw", $changes or exit 1;
    eval(do { local $/; <$source> }) or die $@;
    close $source;
    sub failed {
      if (open my $version, "+>>", $version_file) {
        seek $version, 0, 0;
        my $recorded = grep /failed = true/, <$version>;
        print $version "(window.boardLatest = window.boardLatest || {}).failed = true;\n" if board_changed() && !$recorded;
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
    close $claim;
    exit(board_changed() ? $again : 0);
  ' .scratch/.status/.gitignore .scratch/.status/version.js "$give_up" "$rewrite_again" "$changes" \
    bash --noprofile --norc "$board" --html --no-open </dev/null >/dev/null 2>&1
}
