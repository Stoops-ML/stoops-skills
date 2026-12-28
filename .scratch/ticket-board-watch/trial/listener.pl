# Throwaway listener for the ticket 04 trial. `run <dir>` listens; `status <out>` reports.
use strict;
use warnings;
use IO::Socket::INET;
use IO::Select;
use Time::HiRes qw(time);
use POSIX qw(strftime);

my ($mode, $dir) = @ARGV;
$mode eq 'run' ? run($dir) : status($dir);

sub stamp { strftime('%Y-%m-%d %H:%M:%S', localtime(shift // time)) }

sub slurp {
    my ($file) = @_;
    open my $in, '<', $file or return '';
    local $/;
    return <$in> // '';
}

sub spew {
    my ($file, $text) = @_;
    open my $out, '>', "$file.tmp" or return;
    print $out $text;
    close $out;
    rename "$file.tmp", $file;
}

sub winpid { my $p = slurp("/proc/$_[0]/winpid"); $p =~ s/\s+//g; return $p || '?' }

sub run {
    my ($dir) = @_;
    my $log = "$dir/listener.log";
    my $note = sub {
        open my $out, '>>', $log or return;
        print $out stamp(), "  ", @_, "\n";
    };

    my $server = IO::Socket::INET->new(LocalAddr => '127.0.0.1', LocalPort => 0, Listen => 16)
        or die "Cannot listen: $!\n";
    my $port = $server->sockport;
    open my $rand, '<:raw', '/dev/urandom' or die "No random source: $!\n";
    read($rand, my $bytes, 16) == 16 or die "No random source\n";
    my $token = unpack 'H*', $bytes;
    spew("$dir/watch.js", "window.trialWatcher = { port: $port, token: \"$token\" };\n");

    my $parent = getppid;
    $note->("start pid=$$ winpid=", winpid($$), " parent=$parent parent-winpid=", winpid($parent), " port=$port");
    print "Listening on 127.0.0.1:$port (pid $$). Log: $log\nLeave this running.\n";

    for my $signal (qw(HUP INT TERM QUIT)) {
        $SIG{$signal} = sub { $note->("end: signal $signal"); exit 0 };
    }

    my $state = 'watching';
    my (%last, %hidden, $longest, $longest_hidden, $heard, $parent_gone, $beat_at);
    $longest = $longest_hidden = $beat_at = 0;
    $heard = time;
    my $select = IO::Select->new($server);

    while (1) {
        my $now = time;
        if ($now - $beat_at >= 1) {
            $beat_at = $now;
            spew("$dir/beat", int($now) . " $$ " . winpid($$) . "\n");
            if (!$parent_gone && (getppid != $parent || !kill 0, $parent)) {
                $parent_gone = 1;
                $note->("the script that started this listener is gone; the listener is still running");
            }
        }
        if (-e "$dir/stop") { $note->("end: trial.sh stop"); last }
        if ($now - $heard > 1800) { $note->("end: no request for 30 minutes"); last }
        next unless $select->can_read(0.5);
        my $client = $server->accept or next;

        # One request at a time, and a connection the browser opens early and leaves empty
        # is dropped rather than waited on.
        my $head = '';
        my $ready = IO::Select->new($client);
        while ($head !~ /\r\n\r\n/ && length($head) < 8192 && $ready->can_read(0.5)) {
            sysread($client, $head, 4096, length $head) or last;
        }
        my ($method, $target) = $head =~ /^([A-Z]+) (\S+)/;
        if (!$method) { close $client; next }

        my ($path, $query) = split /\?/, $target, 2;
        my %q = map { my ($k, $v) = split /=/, $_, 2; ($k, $v // '') } split /&/, $query // '';
        my ($origin) = $head =~ /^Origin:[ \t]*([^\r\n]*)/mi;
        my ($code, $body) = ('200 OK', '');

        if ($method eq 'OPTIONS') {
            $code = '204 No Content';
            $note->("preflight $path origin=", $origin // '-');
        } elsif (($q{token} // '') ne $token) {
            ($code, $body) = ('403 Forbidden', '{"error":"token"}');
            $note->("refused $method $path: no token or a wrong one");
        } else {
            my $at = time;
            $heard = $at;
            my $load = $q{load} // '-';
            if (!exists $last{$load}) {
                my ($agent) = $head =~ /^User-Agent:[ \t]*([^\r\n]*)/mi;
                my ($previous) = sort { $b <=> $a } values %last;
                $note->("new page load $load (number ", $q{n} // '?', ")",
                    defined $previous ? sprintf(', %.1f s after the last request', $at - $previous) : '',
                    " origin=", $origin // '-', " agent=", $agent // '-');
            } else {
                my $gap = $at - $last{$load};
                my $was_hidden = $hidden{$load} || $q{hidden};
                if ($gap > 5) {
                    $note->(sprintf 'gap %.1f s%s on load %s', $gap, $was_hidden ? ' (tab hidden)' : '', $load);
                }
                if ($gap > $longest) {
                    $longest = $gap;
                    spew("$dir/longest", sprintf "%.1f\n", $gap);
                }
                if ($was_hidden && $gap > $longest_hidden) {
                    $longest_hidden = $gap;
                    spew("$dir/longest-hidden", sprintf "%.1f\n", $gap);
                }
            }
            $last{$load} = $at;
            $hidden{$load} = $q{hidden};
            if ($method eq 'POST' && ($path eq '/pause' || $path eq '/resume')) {
                $state = $path eq '/pause' ? 'paused' : 'watching';
                $note->("command $path from load $load");
            }
            $body = "{\"state\":\"$state\"}";
        }

        print $client "HTTP/1.1 $code\r\n",
            "Access-Control-Allow-Origin: *\r\n",
            "Access-Control-Allow-Methods: GET, POST\r\n",
            "Access-Control-Allow-Private-Network: true\r\n",
            "Cache-Control: no-store\r\n",
            "Content-Type: application/json\r\n",
            "Content-Length: ", length $body, "\r\n",
            "Connection: close\r\n\r\n", $body;
        close $client;
    }
}

sub status {
    my ($out) = @_;
    my @runs = grep { -d } glob("\Q$out\E/run-*");
    print "No runs yet.\n" unless @runs;
    for my $run (@runs) {
        my ($name) = $run =~ m{([^/]+)$};
        my ($beat, $pid, $win) = split ' ', slurp("$run/beat");
        my $log = slurp("$run/listener.log");
        my $ago = $beat ? int(time - $beat) : undef;
        print "\n$name\n";
        if (defined $ago && $ago < 10 && $log !~ / end: /) {
            print "  ALIVE (pid $pid, Windows pid $win). Stop it with: trial.sh stop\n";
        } else {
            print "  gone", $beat ? "; last alive " . stamp($beat) : '', "\n";
        }
        my $longest = slurp("$run/longest") || "-\n";
        my $hidden = slurp("$run/longest-hidden") || "-\n";
        print "  longest gap (s): $longest  longest gap with the tab hidden (s): $hidden";
        print map("  $_\n", grep { !/ gap \d/ } split /\n/, $log);
    }
}
