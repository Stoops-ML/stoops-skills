#!/usr/bin/env bash
# Drift check: a PreToolUse hook for the Bash and PowerShell tools.
#
# A `git commit` by Claude that stages a source file must also change a
# Requirements area file (docs/requirements/*.md other than README.md), or its
# message's closing paragraphs (the unbroken run of trailer-only paragraphs
# that ends it) must hold "Requirements: unchanged — <reason>"
# (no observable change) or "Requirements: restored — req-xxx-nnn" (a fix that
# brings the code back in line with that active, unchanged requirement).
# Files that can't change behaviour (tests, lockfiles, docs, plumbing, and the
# repo's own docs/requirements/.drift-ignore patterns) don't count as source.
# Where the requirements README's Area table gives an Area source paths, each
# Area whose source is staged answers for itself: with a change to its area
# file, a "restored" trailer naming one of its requirements, or an "unchanged"
# trailer that names it, as in "Requirements: unchanged (xxx) — <reason>", or
# names none. Source no Area claims takes any area file or trailer. Ownership
# of a path HEAD (an amend: HEAD's parent) has is read from the table there,
# and of any other path from the staged table.
# Such a commit is also denied, whatever its trailers say, when the staged table
# still gives a path whose last file the commit removes, or when it renames a
# file from an owned path to one no Area claims.
# A commit that stages an area file is denied when a requirement it adds, or
# whose Statement it changes, has more than one "shall" (lib/req-check.sh).
# A commit that stages an area file, the requirements README or a test file is
# denied when the index has a broken trace that the base doesn't, or lists a
# new test whose name has no live Requirement ID (lib/trace-check.sh); no
# trailer overrides it.
# A commit that finishes a merge is held only to what the resolution wrote:
# files matching neither the other branch nor git's own automatic merge.
# Commits the hook can't fully see (-a, paths, staging in the same command, or
# a message only an editor would supply) are denied with the fix. A message
# fed to `-F -` is read from a heredoc on the commit and from no other standard
# input.
#
# Active only in repos that have docs/requirements/README.md. Everything else
# passes silently: non-commit commands, other git subcommands, other repos.
# A command the shell runs from a substitution ($(…), `…`, PowerShell's @(…)),
# quoted or not, is read like any other.
# The repo is the one the commit goes to: cd, pushd, Set-Location and git -C
# with a literal path are followed. When the directory can't be worked out, the
# commit is denied if the session's directory is in an active repo.
#
# Needs only bash, git, coreutils and the perl + JSON::PP that ship with Git Bash. Any
# unexpected failure exits non-zero, and hooks.json sets onFailure: "block", so
# a broken hook blocks the commit instead of letting drift through.

set -euo pipefail

# The hook runs on every shell command, so one with no "commit" in it exits
# here, before anything else starts. Only input that looks like a whole JSON
# object may: empty or cut-off input goes on to perl, which fails on it. A
# command that spells the word in pieces (git com''mit) is a documented limit.
input="$(cat)"   # a failed read fails the hook
[[ "$input" != '{'*'}' || "$input" == *commit* ]] || exit 0

# Reads the PreToolUse JSON on stdin and finds the first `git … commit` in
# tool_input.command, tokenizing it with bash or PowerShell quoting rules.
# Prints NUL-terminated key/value pairs: "cwd" once, then for each commit the
# steps from there to its directory ("dir" per literal cd or `git -C <dir>`,
# "nodir" where one can't be worked out) and "commit". Then, for the first
# commit, what its arguments say:
# "message" per -m, "file" per -F, "reuse" per -C, "trailer" per --trailer,
# "amend", "no_edit", "stdin" with the body of the heredoc that is the commit's
# standard input when `-F -` reads it, "unreadable" when a message value holds a
# shell expansion, and "unseeable" when the staged files aren't the whole story (-a,
# paths, an unknown option, another git command before the commit or a second
# commit after it, or a redirected index).
IFS= read -r -d '' PARSE_INPUT <<'PERL' || [ -n "$PARSE_INPUT" ]   # 1 at EOF; empty fails
use strict;
use warnings;
use JSON::PP;
use Encode qw(encode);

binmode STDIN;
my $raw = do { local $/; <STDIN> };
my $in = JSON::PP->new->utf8->decode($raw);
my $tool = $in->{tool_name} // '';
my $command = ref $in->{tool_input} eq 'HASH' ? $in->{tool_input}{command} : undef;
my $powershell = $tool eq 'PowerShell';

sub out { print encode('UTF-8', "$_[0]\0$_[1]\0") }

out('cwd', $in->{cwd} // '.');
exit 0 unless defined $command && !ref $command;

# A script is split into segments at && || ; | & ( ) { } and newlines. Each
# segment is a list of words; a word is [text, expands], where expands means the
# shell would substitute a variable or command into it, so its text isn't what
# git gets. What a substitution runs is a script of its own, read by
# read_script, which gives each of these a fresh value.
our @segments;
our @separators;   # what came before each segment
# The scripts substituted into each segment, by its index.
our %substituted;
our ($word, $in_word, $expands);
# The closers of the ( and { open in the word being read, and of those a blank or
# a separator cut it before they closed.
our (@open, @unclosed);
# What ends the script being read: ) or ` for a substitution, else nothing.
our $closer = '';
sub end_word {
  push @{ $segments[-1] }, [$word, $expands] if $in_word;
  push @unclosed, @open;
  ($word, $in_word, $expands, @open) = ('', 0, 0);
}
my %ps_escapes = (n => "\n", t => "\t", r => "\r", 0 => "\0");

# The redirections left out of a segment's words, since the shell takes them and
# git never sees them. Each is matched whole, up to a blank or a separator, with
# a target that is plainly one name: a path, "…" or '…', holding at most $NAME.
# Any other redirection stays in the words, so a commit that has one is
# unseeable: its target may run a command, or end sooner than it seems to and
# leave a path.
my $variable = qr/\$[A-Za-z_][A-Za-z0-9_]*/;
my $quoted = qr/'[ -&(-~]*'|"(?:[ !#%-\[\]-_a-~]|$variable)*"/;
my $redirection = $powershell
  ? qr/(?:[1-6*]>&1|[1-6*]?>>?[ \t]*(?:$quoted|(?:[A-Za-z0-9_.\/\\:~-]|$variable)+))(?=[ \t\n;|)]|\z|(??{ $closer eq '`' ? '`' : '(?!)' }))/
  : qr/(?:[0-9]?>&[0-9]|(?:&>>?|[0-9]?(?:>>|>\||>|<))[ \t]*(?:$quoted|(?:[A-Za-z0-9_.\/:~-]|$variable)+))(?=[ \t\n;|&)]|\z|(??{ $closer eq '`' ? '`' : '(?!)' }))/;

# The length of the redirection at position $_[0], or 0. One can only start
# where a word could.
sub redirection_at {
  my ($at) = @_;
  return 0 if $in_word;
  pos($command) = $at;
  return $command =~ /\G$redirection/gc ? $+[0] - $at : 0;
}

# Whether the shell would expand a `$` at position $_[0] of $_[1].
sub expansion_at {
  my ($at, $text) = @_;
  my $next = substr $text, $at + 1, 1;
  return $powershell ? $next =~ /[A-Za-z0-9_{(?\$^:]/ : $next =~ /[A-Za-z0-9_{(?!@#*\$-]/;
}

# The multi-line message forms the tools use, matched at position $_[0]; on a
# match, returns the message, the length matched and whether it expands. Bash:
# a heredoc in a command substitution, "$(cat <<'EOF' … EOF )", whose body is
# literal when the delimiter is quoted. PowerShell: a here-string, @' … '@
# (literal) or @" … "@ (backtick escapes and variables).
sub multiline_message {
  my ($at) = @_;
  my $rest = substr $command, $at;
  if (!$powershell && $rest =~ /^\$\(\s*cat\s+<<(-?)\s*(['"]?)(\w+)\2[ \t]*\r?\n(.*?)\r?\n\t*\3[ \t]*\r?\n\s*\)/s) {
    my ($strip, $quoted, $body, $length) = ($1, $2, $4, $+[0]);
    $body =~ s/^\t+//mg if $strip;
    # One whose body the shell would change is read as any other substitution.
    return if !$quoted && ($body =~ /[`\\]/ || grep { expansion_at($_, $body) } indexes($body));
    return ($body, $length, 0);
  }
  if ($powershell && $rest =~ /^@(['"])[ \t]*\r?\n(.*?)\r?\n\1@/s) {
    my ($quote, $body, $length) = ($1, $2, $+[0]);
    my $expands = 0;
    if ($quote eq '"') {
      $expands = grep { expansion_at($_, $body) } indexes($body);
      $body =~ s/`(.)/$ps_escapes{$1} \/\/ $1/ge;
    }
    return ($body, $length, $expands);
  }
  return;
}

# Positions of every `$` in $_[0].
sub indexes {
  my ($text) = @_;
  my @at;
  push @at, $-[0] while $text =~ /\$/g;
  return @at;
}

# A heredoc opener: <<WORD, <<'WORD', <<"WORD" or <<\WORD, with or without the
# dash. <<< is a here-string, and a delimiter starting with a digit is a shift.
my $heredoc = qr/<<(?!<)(-?)[ \t]*(?:'([^'\n]*)'|"([^"\\\$`\n]*)"|(\\?)([A-Za-z_][A-Za-z0-9_.-]*))(?=[ \t\r\n;&|<>()]|\z)/;
# Opened on this line: [delimiter, strips tabs, quoted], then the body once its
# closing line is found.
our @heredocs;

# Queues the heredoc opened at position $_[0], if one is, and returns it with
# the opener's length.
sub open_heredoc {
  my ($at) = @_;
  return if $at > 0 && substr($command, $at - 1, 1) eq '<';
  pos($command) = $at;
  return unless $command =~ /\G$heredoc/gc;
  my $opened = [$2 // $3 // $5, $1 eq '-', !defined $5 || $4 ne ''];
  push @heredocs, $opened;
  return ($opened, $+[0] - $at);
}

# The segments, by index, whose standard input a file or descriptor redirects.
our %stdin_redirected;

# What the shell runs from an unquoted heredoc's body: the commands in its
# $(…) and `…`, one per line. Undef when they can't all be told apart.
sub substitutions {
  my ($body) = @_;
  $body =~ s/\\[\\\$`]//g;
  my $commands = '';
  while ($body =~ s/\$(\((?:[^()]++|(?-1))*\))|`([^`]*)`//) {
    my $inner = defined $1 ? substr($1, 1, -1) : $2;
    (my $unquoted = $inner) =~ s/"(?:\\.|[^"\\])*"|'[^']*'//g;
    return undef if $unquoted =~ /["']/;
    $commands .= "$inner\n";
  }
  return $body =~ /\$\(|`/ ? undef : $commands;
}

# At the line break at position $_[0], replaces the bodies of the heredocs
# opened on that line with what the shell runs from them. A body with no
# closing delimiter, or whose commands can't be told apart, stays.
sub skip_heredocs {
  my ($from, $chars) = ($_[0] + 1, $_[1]);
  while (my $open = shift @heredocs) {
    my ($delimiter, $strip, $quoted) = @$open;
    my $tabs = $strip ? qr/\t*/ : qr//;
    pos($command) = $from;
    last unless $command =~ /^$tabs\Q$delimiter\E\r?(?:\n|\z)/mgc;
    my ($start, $end) = ($-[0], $+[0]);
    my $body = substr $command, $from, $start - $from;
    $body =~ s/^\t+//mg if $strip;
    # The body is kept only where bash surely ends it on this line: a closing
    # line ends in CR just when the opener's line does (the command's last line
    # may have neither), and no line before it starts "EOF)", which ends the
    # body inside $( ).
    my $crlf = substr($command, $_[0] - 1, 1) eq "\r";
    my $close = substr $command, $start, $end - $start;
    $open->[3] = $body
      if ($close =~ /\r/ ? $crlf : !$crlf || $close !~ /\n/)
      && $body !~ /^\Q$delimiter\E[ \t]*\)/m;
    my $run = $quoted ? '' : substitutions(substr $command, $from, $start - $from);
    if (!defined $run) { $from = $end; next }
    substr($command, $from, $end - $from) = $run;
    splice @$chars, $from, $end - $from, split //, $run;
    $from += length $run;
  }
  @heredocs = ();
}

# The verbs that change the shell's directory.
my $cd_verb = $powershell ? qr/^(?:cd|chdir|sl|set-location|pushd|push-location)$/i : qr/^(?:cd|pushd)$/;

# Whether the word being read names a directory: what follows git -C, or an
# argument of a cd.
sub directory_argument {
  my @w = @{ $segments[-1] };
  return @w && ($w[-1][0] eq '-C' || $w[0][0] =~ $cd_verb);
}

my @c = split //, $command;

# Reads the substitution that opens at position $_[0] with a ( or a backtick,
# files its script under the segment being read, and returns the position of its
# closer. Where no closer is found (the syntax is wrong, or more than the hook
# parses), returns undef: the caller reads on as if nothing opened here, so what
# follows isn't swallowed.
sub substitution {
  my ($at) = @_;
  my ($script, $end) = read_script($at + 1, $c[$at] eq '(' ? ')' : '`');
  return undef if $end >= @c;
  push @{ $substituted{$#segments} }, $script;
  return $end;
}

# Adds the substitution at position $_[1], opened by the ( or backtick at
# position $_[0], to the word being read, and returns where it ends.
sub substituted_word {
  my ($open, $from) = @_;
  my $end = substitution($open) // return undef;
  ($word, $in_word, $expands) = ($word . substr($command, $from, $end - $from + 1), 1, 1);
  return $end;
}

# Reads the script that starts at position $_[0] and ends at the closer $_[1],
# and returns it with the position where it ended.
sub read_script {
  my ($i, $close) = @_;
  local @segments = ([]);
  local @separators = ('');
  local (%substituted, %stdin_redirected, @open, @unclosed, @heredocs);
  local ($word, $in_word, $expands) = ('', 0, 0);
  local $closer = $close;
  my $depth = 0;   # ( … ) open inside this script
  for (; $i < @c; $i++) {
    my $ch = $c[$i];
    my ($opened, $opener_length) = !$powershell && $ch eq '<' ? open_heredoc($i) : ();
    if ($powershell && $ch eq '@' and my ($body, $length, $body_expands) = multiline_message($i)) {
      ($word, $in_word) = ($word . $body, 1);
      $expands ||= $body_expands;
      # An expandable here-string runs each $( … ) that no backtick escapes.
      my ($raw, $done) = (substr($command, $i, $length), 0);
      while ($raw =~ /^@"/ && $raw =~ /(`.)|\$\(/gs) {
        next if defined $1;
        my $open = $i + $-[0] + 1;
        $done = substitution($open) // $done if $open > $done;
      }
      $i += $length - 1;
    } elsif (!$in_word && $ch eq '#' && !(!$powershell && @unclosed && $unclosed[-1] eq '}')) {
      # A comment, up to the line break, which still ends the command. Inside
      # ${ … }, a # is text.
      $i++ while $i + 1 < @c && $c[$i + 1] ne "\n" && !($closer eq '`' && $c[$i + 1] eq '`');
    } elsif ($powershell && !$in_word && $ch eq '<' && substr($command, $i + 1, 1) eq '#'
        && (my $end = index $command, '#>', $i + 2) >= 0) {
      $i = $end + 1;   # a block comment; one that never closes stays in the words
    } elsif ($ch =~ /[<>&0-9*]/ && (my $redirected = redirection_at($i))) {
      $stdin_redirected{$#segments} = 1 if substr($command, $i, $redirected) =~ /^(?:0?<|0>)/;
      $i += $redirected - 1;
    } elsif (!$powershell && !$in_word && ($opened || substr($command, $i, 3) eq '<<<')) {
      # A heredoc or here-string that starts a word: the word holds what it is,
      # for the commit's arguments, and is otherwise text like any other.
      my $length = $opened ? $opener_length : 3;
      push @{ $segments[-1] }, [substr($command, $i, $length), 0, $opened // 'here-string'];
      $i += $length - 1;
    } elsif ($ch eq '`' && $closer eq '`') {
      last;
    } elsif ((!$powershell && $ch eq '`'
          || $ch eq '(' && ($word =~ /\$$/ || $powershell && ($word =~ /\@$/ || !$in_word && directory_argument())))
        && defined(my $closed = substituted_word($i, $i))) {
      # A substitution, or a directory PowerShell works out in ( … ): part of one
      # word, so what follows it still belongs to the command around it.
      $i = $closed;
    } elsif ($ch eq "'") {
      $in_word = 1;
      # In Bash's $'…' a backslash escapes, so \' doesn't close it.
      my $ansi = !$powershell && $i && $c[$i - 1] eq '$' && ($i < 2 || $c[$i - 2] ne '\\');
      while (++$i < @c) {
        if ($ansi && $c[$i] eq '\\' && $i + 1 < @c) { $word .= $c[$i] . $c[++$i]; next }
        if ($c[$i] eq "'") {
          if ($powershell && $i + 1 < @c && $c[$i + 1] eq "'") { $word .= "'"; $i++; next }
          last;
        }
        $word .= $c[$i];
      }
    } elsif ($ch eq '"') {
      $in_word = 1;
      while (++$i < @c) {
        my $d = $c[$i];
        last if $d eq '"' && !($powershell && $i + 1 < @c && $c[$i + 1] eq '"');
        if ($d eq '"') { $word .= '"'; $i++; next }
        if ($d eq '$' && $i + 1 < @c && $c[$i + 1] eq '(') {
          my @message = $powershell ? () : multiline_message($i);
          if (@message) {
            my ($body, $length, $body_expands) = @message;
            $word .= $body;
            $expands ||= $body_expands;
            $i += $length - 1;
            next;
          }
          if (defined(my $closed = substituted_word($i + 1, $i))) { $i = $closed; next }
        }
        if (!$powershell && $d eq '`' && defined(my $closed = substituted_word($i, $i))) { $i = $closed; next }
        $expands = 1 if $d eq '$' && expansion_at($i, $command) || !$powershell && $d eq '`';
        if (!$powershell && $d eq '\\' && $i + 1 < @c && $c[$i + 1] =~ /[\\"\$`\n]/) {
          $i++;
          $word .= $c[$i] unless $c[$i] eq "\n";
          next;
        }
        if ($powershell && $d eq '`' && $i + 1 < @c) {
          $i++;
          $word .= $ps_escapes{ $c[$i] } // $c[$i];
          next;
        }
        $word .= $d;
      }
    } elsif (!$powershell && $ch eq '\\' && substr($command, $i + 1, 1) eq "\n") {
      $i++;   # a continuation: the shell joins the lines, even inside a word
    } elsif ($powershell && !$in_word && $ch eq '`' && substr($command, $i + 1, 2) =~ /^(\r?\n)/) {
      $i += length $1;
    } elsif ((!$powershell && $ch eq '\\') || ($powershell && $ch eq '`')) {
      $in_word = 1;
      $i++;
      $word .= $c[$i] if $i < @c && $c[$i] ne "\n";
    } elsif ($ch =~ /[({]/ && $word =~ /[\$\@]$/ || @open && $ch =~ /[(){}]/) {
      # ${var}, $(cmd), HEAD@{1}: part of the word, not a separator.
      if ($ch =~ /[({]/) {
        push @open, $ch eq '(' ? ')' : '}';
      } else {
        pop @open;
      }
      $expands = 1 if $word =~ /\$$/ && $ch =~ /[({]/;
      $word .= $ch;
    } elsif ($ch eq ')' && $closer eq ')' && !$depth && !(@unclosed && $unclosed[-1] eq ')')) {
      last;
    } elsif ($ch =~ /[;&|\n(){}]/) {
      end_word();
      if ($ch eq '(') { $depth++ } elsif ($ch eq ')' && $depth) { $depth-- }
      my $separator = $ch;
      if ($i + 1 < @c && $c[$i + 1] eq $ch && $ch =~ /[&|]/) { $i++; $separator .= $ch }
      # One that closes what a cut word opened isn't a subshell or a block of
      # its own.
      if (@unclosed && $ch eq $unclosed[-1]) {
        pop @unclosed;
        $separator = '';
      }
      skip_heredocs($i, \@c) if $ch eq "\n" && @heredocs;
      push @segments, [];
      push @separators, $separator;
    } elsif ($ch =~ /\s/) {
      end_word();
    } else {
      # A Bash `<` that nothing above read, such as one glued to a word, still
      # redirects standard input.
      $stdin_redirected{$#segments} = 1 if !$powershell && $ch eq '<';
      $in_word = 1;
      $expands = 1 if $ch eq '$' && expansion_at($i, $command) || !$powershell && $ch eq '`';
      $word .= $ch;
    }
  }
  end_word();
  return ({ segments => [@segments], separators => [@separators],
    substituted => {%substituted}, stdin_redirected => {%stdin_redirected} }, $i);
}
my ($script) = read_script(0, '');

# git commit's options, by full name (git also accepts abbreviations; the hook
# doesn't, so an abbreviation counts as unknown). Each maps to what it means
# for the check: a key to emit with its value, "unseeable", or "" (no effect).
# Unknown options are unseeable: the hook can't tell what they'd change.
my %long_value = (message => 'message', file => 'file', 'reuse-message' => 'reuse',
  trailer => 'trailer', 'pathspec-from-file' => 'unseeable', 'reedit-message' => '',
  fixup => '', squash => '', author => '', date => '', template => '', cleanup => '');
my %long_flag = (all => 'unseeable', include => 'unseeable', only => 'unseeable',
  interactive => 'unseeable', patch => 'unseeable', amend => 'amend', 'no-edit' => 'no_edit',
  map { $_ => '' } qw(edit signoff no-signoff verify no-verify allow-empty
    allow-empty-message quiet verbose dry-run status no-status short branch
    porcelain long null reset-author no-post-rewrite gpg-sign no-gpg-sign
    untracked-files pathspec-file-nul));
my %short_value = (m => 'message', F => 'file', C => 'reuse', c => '', t => '');
my %short_flag = (a => 'unseeable', i => 'unseeable', o => 'unseeable', p => 'unseeable',
  map { $_ => '' } qw(e s n q v z h));

# The last -F or --file value of the commit being read.
my $message_file = '';

# Emits what one option means. A value the shell would expand can't be read.
sub commit_option {
  my ($meaning, $value) = @_;
  return if $meaning eq '';
  return out('unseeable', '') if $meaning eq 'unseeable';
  return out('unreadable', '') if $value && $value->[1];
  out($meaning, $value ? $value->[0] : '');
  $message_file = $value ? $value->[0] : '' if $meaning eq 'file';
}

# Whether the shell would change an unquoted heredoc's body: an expansion, or a
# backslash it processes. A lone backslash stays as it is, unlike in
# multiline_message, which counts any.
sub body_expands {
  my ($body) = @_;
  return $body =~ /`|\$\[|\\[\$`\\\n]/ || grep { expansion_at($_, $body) } indexes($body);
}

# Emits what the commit's arguments mean for the check.
sub parse_commit_args {
  my ($stdin_redirected, @given) = @_;
  # Heredocs and here-strings are the shell's: set them aside. @fed holds each
  # one, undef for a here-string.
  my (@w, @fed);
  while (@given) {
    my $word = shift @given;
    if (!$word->[2]) { push @w, $word }
    elsif (ref $word->[2]) { push @fed, $word->[2] }
    else { push @fed, undef; shift @given }   # with the word it feeds
  }
  while (@w) {
    my $arg = shift(@w)->[0];
    if ($arg eq '--') { out('unseeable', '') if @w; last }
    if ($arg =~ /^--([^=]+)(?:=(.*))?$/s) {
      my ($name, $attached) = ($1, $2);
      if (exists $long_value{$name}) {
        commit_option($long_value{$name}, defined $attached ? [$attached, 0] : shift @w);
      } elsif (exists $long_flag{$name}) {
        commit_option($long_flag{$name});
      } else {
        out('unseeable', '');
      }
    } elsif ($arg =~ /^-(.+)$/s) {
      my @flags = split //, $1;   # a cluster such as -am "msg"
      while (defined(my $flag = shift @flags)) {
        if (exists $short_value{$flag}) {
          commit_option($short_value{$flag}, @flags ? [join('', @flags), 0] : shift @w);
          last;
        }
        last if $flag eq 'S' || $flag eq 'u';   # optional value, attached only
        exists $short_flag{$flag} ? commit_option($short_flag{$flag}) : out('unseeable', '');
      }
    } else {
      out('unseeable', '');   # a pathspec
    }
  }
  # Only -F - reads standard input, and only one heredoc that alone redirects it
  # is read. Beside anything else, a heredoc leaves the commit unseeable.
  if ($message_file eq '-') {
    my $heredoc_fed = @fed == 1 && !$stdin_redirected ? $fed[0] : undef;
    return unless $heredoc_fed;
    my (undef, undef, $quoted, $body) = @$heredoc_fed;
    out('stdin', $body) if defined $body && ($quoted || !body_expands($body));
  } elsif (@fed) {
    out('unseeable', '');
  }
}

# Words that can come before a command without being it: shell keywords, and
# what's left of a PowerShell block once ( ) { } have split the segments.
my %leading = map { $_ => 1 } qw(if then else elif do while until time ! fi done);

# git subcommands that leave the index alone. Any other git command in the same
# tool call, before the commit, may change what the commit includes.
my %read_only = map { $_ => 1 } qw(status diff log show rev-parse ls-files
  branch fetch remote config describe blame grep shortlog cat-file help
  version reflog);

# Where the shell is by each command, as the steps from the session's
# directory: [dir => path] for a cd to a literal path, ['nodir'] where the
# directory can't be worked out. A cd is followed only in the forms known to
# take effect for what comes after it; any other is a 'nodir'.
my @steps;
my @pushed;   # the steps before each pushd; undef where they can't be told
my @subshells;   # where the shell was outside each open ( … ) or $( … )
our $blocks = 0;   # open { }, if, loop and case
my $joined = '';   # the && || | that leads to the next command
# The && list being read: whether it holds a cd, whether a command other than
# a cd came first (so a later cd may not run), whether such a cd was followed,
# and whether the last command was a cd.
my ($list_cd, $list_other, $list_unsure, $after_cd) = (0, 0, 0, 0);
my $end_list = sub {
  push @steps, ['nodir'] if $list_unsure;
  ($list_cd, $list_other, $list_unsure, $after_cd, $joined) = (0, 0, 0, 0, '');
};

# Everything a subshell, or a block that never goes on, leaves as it was.
sub place {
  return [[@steps], [@pushed], $joined, $list_cd, $list_other, $list_unsure, $after_cd];
}
sub return_to {
  my ($steps, $pushed);
  ($steps, $pushed, $joined, $list_cd, $list_other, $list_unsure, $after_cd) = @{ $_[0] };
  (@steps, @pushed) = ();
  @steps = @$steps;
  @pushed = @$pushed;
}

# Takes in the separator before a command.
sub separate {
  my ($separator) = @_;
  if ($separator =~ /^\$?[()]$/) {
    # A subshell in Bash; PowerShell keeps a location changed inside.
    if ($powershell) { }
    elsif ($separator =~ /\($/) {
      push @subshells, place();
      ($list_cd, $list_other, $list_unsure, $after_cd, $joined) = (0, 0, 0, 0, '');
    }
    elsif (@subshells) { return_to(pop @subshells) }
  }
  elsif ($separator eq '{') { $blocks++ }
  elsif ($separator eq '}') { $blocks-- if $blocks }
  elsif ($separator eq '&&' || $separator eq '||' || $separator eq '|') {
    # Bash runs both sides of a pipe in subshells.
    push @steps, ['nodir'] if $separator eq '|' && $after_cd && !$powershell;
    $joined = $separator;
  } elsif ($separator eq ';' || $separator eq '&' || $separator eq "\n" && $joined eq '') {
    push @steps, ['nodir'] if $separator eq '&' && $after_cd && !$powershell;
    $end_list->();
  }
}

# The step a cd with the arguments given takes.
sub cd_step {
  my @w = @_;
  # How PowerShell reports a failure changes nothing about where it goes.
  for (my $i = 0; $powershell && $i < @w; ) {
    my ($name, $value) = split /:/, $w[$i][0], 2;
    my $count = defined $value ? 1 : 2;
    $value //= $i + 1 < @w && !$w[$i + 1][1] ? $w[$i + 1][0] : '';
    if ($name =~ /^-(?:erroraction|ea)$/i && !$w[$i][1] && $value =~ /^(?:stop|continue|silentlycontinue|ignore)$/i) {
      splice @w, $i, $count;
    } else {
      $i++;
    }
  }
  my $option = $powershell ? qr/^-(?:path|literalpath|passthru)$/i : qr/^-[LPe@]+$/;
  shift @w while @w && $w[0][0] =~ $option;
  shift @w if !$powershell && @w && $w[0][0] eq '--';
  return ['nodir'] unless @w == 1 && !$w[0][1] && $w[0][0] !~ /^[-+]/;
  return [dir => $w[0][0]];
}

# Follows one command: its cd, if it is one.
sub follow {
  my ($leading_words, @w) = @_;
  return unless @w;
  my $verb = $w[0][0];
  $after_cd = 0;
  # `cd x || exit` goes on only where the cd worked; after any other ||, the
  # shell may be on either side of it.
  if ($joined eq '||' && $list_cd && $verb !~ /^(?:exit|return|throw)$/) {
    push @steps, ['nodir'];
  }
  my $sure = !$leading_words && !$blocks && $joined ne '||' && ($powershell || $joined ne '|');
  if ($verb =~ /^(?:popd|pop-location)$/i) {
    # A plain popd that surely runs goes back to where its pushd started.
    my $before = $sure && @w == 1 ? pop @pushed : undef;
    if ($before) { @steps = @$before } else { push @steps, ['nodir'] }
    $list_unsure = 1 if $list_other;
    ($list_cd, $after_cd) = (1, 1);
  } elsif ($verb =~ $cd_verb) {
    my $step = $sure ? cd_step(@w[1 .. $#w]) : ['nodir'];
    push @pushed, $step->[0] eq 'dir' ? [@steps] : undef if $verb =~ /^(?:pushd|push-location)$/i;
    push @steps, $step;
    $list_unsure = 1 if $list_other;
    ($list_cd, $after_cd) = (1, 1);
  } else {
    $list_other = 1;
  }
  $joined = '';
}

# The index of the } that closes the block opening at segment $_[0], when the
# shell never goes on past that block: its last command is a plain exit, and
# the block isn't piped or sent to the background. 0 otherwise.
sub exiting_block {
  my ($from) = @_;
  my $last;
  for my $j ($from .. $#segments) {
    my $separator = $j == $from ? '' : $separators[$j];
    return 0 if $separator =~ /[({]$/;
    if ($separator eq '}') {
      return 0 unless defined $last && !@{ $segments[$j] };
      return 0 if ($separators[$j + 1] // '') =~ /^[|&]$/;
      return 0 if grep { $separators[$_] !~ /^[;\n]$/ } $last + 1 .. $j - 1;
      return 0 unless $last == $from || $separators[$last] =~ /^[;\n]$/;
      return $segments[$last][0][0] =~ /^(?:exit|return|throw)$/ ? $j : 0;
    }
    $last = $j if @{ $segments[$j] };
  }
  return 0;
}

my ($found, $changed_earlier) = (0, 0);

# Follows a script's commands in the order they run, each after what is
# substituted into it.
sub walk {
  my ($script) = @_;
  local @segments = @{ $script->{segments} };
  local @separators = @{ $script->{separators} };
  my ($block_end, $before_block) = (0);
  for my $k (0 .. $#segments) {
    # `cd x || { …; exit 1; }` goes on only where the cd worked. Inside the block
    # it didn't, so a commit there has no directory to check.
    my $failed_cd = $separators[$k] eq '{' && $joined eq '||' && $list_cd && !$block_end
      ? exiting_block($k) : 0;
    if ($failed_cd) { ($block_end, $before_block, $joined) = ($failed_cd, place(), '') }
    separate($separators[$k]);
    push @steps, ['nodir'] if $failed_cd;
    if ($block_end && $k == $block_end) {
      return_to($before_block);
      ($block_end, $joined) = (0, '');   # the || led to the block, not past it
    }
    for my $inner (@{ $script->{substituted}{$k} // [] }) {
      my ($before_joined, $before_blocks) = ($joined, $blocks);
      separate('$(');
      walk($inner);
      separate('$)');
      ($joined, $blocks) = ($before_joined, $before_blocks);
    }
    my @w = @{ $segments[$k] };
    my $leading_words = 0;
    while (@w && $leading{ $w[0][0] }) {
      my $keyword = shift(@w)->[0];
      $leading_words++;
      next if $powershell;   # its blocks are all { }
      if ($keyword =~ /^(?:if|while|until)$/) { $blocks++ }
      elsif ($keyword =~ /^(?:fi|done)$/) { $blocks-- if $blocks }
    }
    if (!$powershell && @w) {
      if ($w[0][0] =~ /^(?:for|case|select)$/) { $blocks++ }
      elsif ($w[0][0] eq 'esac') { $blocks-- if $blocks }
    }
    my $redirected = 0;   # GIT_INDEX_FILE=…, GIT_DIR=… and the like
    while (@w && $w[0][0] =~ /^([A-Za-z_][A-Za-z0-9_]*)=/) {
      $redirected = 1 if $1 =~ /^GIT_(?:INDEX_FILE|DIR|WORK_TREE|COMMON_DIR|OBJECT_DIRECTORY)$/;
      shift @w;
    }
    follow($leading_words, @w);
    next unless @w && $w[0][0] =~ m{(?:^|[/\\])git(?:\.exe)?$}i;
    shift @w;
    my @dirs;
    while (@w && $w[0][0] =~ /^-/) {
      my $opt = shift(@w)->[0];
      if ($opt eq '-C') {
        my $dir = shift(@w) // ['', 0];
        push @dirs, $dir->[1] ? ['nodir'] : [dir => $dir->[0]];
      }
      elsif ($opt =~ /^--(?:git-dir|work-tree|index-file)(=?)/) { $redirected = 1; shift @w unless $1 }
      elsif ($opt =~ /^(?:-c|--namespace|--config-env)$/) { shift @w }
    }
    next unless @w;
    my $subcommand = shift(@w)->[0];
    if ($subcommand ne 'commit') {
      $changed_earlier = 1 unless $found || $read_only{$subcommand};
      next;
    }
    out($_->[0], $_->[1] // '') for @steps, @dirs;
    out('commit', '');
    if ($found) { out('unseeable', ''); next }   # a second commit goes unchecked
    $found = 1;
    out('unseeable', '') if $changed_earlier || $redirected;
    parse_commit_args($script->{stdin_redirected}{$k}, @w);
  }
}
walk($script);
PERL

# Reads a commit message on stdin, adds the --trailer values given as arguments
# the way git does, and looks in the message's closing paragraphs for
# "Requirements: unchanged — <reason>" (`-` or `--` in place of the em dash),
# with a reason of at least three words. Exits 0 for one that names no Area.
# Failing that it collects the ones that name an Area,
# "Requirements: unchanged (xxx) — <reason>", and each
# "Requirements: restored — req-xxx-nnn"; with any, it prints a line for each,
# "unchanged xxx" or "restored req-xxx-nnn", and exits 10 (the caller checks
# the IDs name active requirements). With none it exits 2 if a
# "Requirements: unchanged" line appears anywhere else or malformed, 3 for such
# a "restored" line, and 1 if there's neither. (Exit 10 is just a code that
# can't be mistaken for a crash: perl dies with 255, and 1-3 already mean "no
# trailer", "bad unchanged" and "bad restored".) A trailer paragraph is one,
# other than the subject paragraph, whose every line is "Token: value" or a
# folded continuation of one. The closing paragraphs are the unbroken run of
# them at the end of the message, so a blank line between the Requirements
# trailer and the attribution lines is fine. git adds --trailer values to the
# last paragraph if it is a trailer paragraph, else in a new one.
IFS= read -r -d '' TRAILER_CHECK <<'PERL' || [ -n "$TRAILER_CHECK" ]   # 1 at EOF; empty fails
binmode STDIN;
my $msg = do { local $/; <STDIN> };
my (@paragraphs, $current);
for (split /\r?\n/, $msg) {
  if (/^\s*$/) { undef $current; next }
  push @paragraphs, ($current = []) unless $current;
  push @$current, $_;
}
my $trailer_line = qr/^[A-Za-z0-9-]+[ \t]*:/;
my $is_trailer_paragraph = sub {
  my @block = @_;
  @block && $block[0] =~ $trailer_line && !grep { $_ !~ $trailer_line && !/^[ \t]+\S/ } @block;
};
if (@ARGV) {
  if (@paragraphs >= 2 && $is_trailer_paragraph->(@{ $paragraphs[-1] })) { push @{ $paragraphs[-1] }, @ARGV }
  else { push @paragraphs, [@ARGV] }
}
my @closing;
for my $paragraph (reverse @paragraphs[1 .. $#paragraphs]) {
  last unless $is_trailer_paragraph->(@$paragraph);
  unshift @closing, @$paragraph;
}
my @named;
for (@closing) {
  next unless /^Requirements:[ \t]*unchanged(?:[ \t]*\(([a-z]{3})\))?[ \t]+(?:\xE2\x80\x94|--?)[ \t]+(.*)$/;
  my ($code, $reason) = ($1, $2);
  my @words = split ' ', $reason;
  next unless @words >= 3;
  exit 0 unless defined $code;
  push @named, $code;
}
my @restored;
for (@closing) {
  push @restored, $1 if /^Requirements:[ \t]*restored[ \t]+(?:\xE2\x80\x94|--?)[ \t]+(req-[a-z]{3}-[0-9]{3})[ \t]*$/;
}
my @lines = map { @$_ } @paragraphs;
exit 2 if !@named && grep { /^[ \t]*Requirements[ \t]*:[ \t]*unchanged\b/i } @lines;
if (@named || @restored) {
  print "unchanged $_\n" for @named;
  print "restored $_\n" for @restored;
  exit 10;
}
exit(grep(/^[ \t]*Requirements[ \t]*:[ \t]*restored\b/i, @lines) ? 3 : 1);
PERL

# Reads a requirements README on stdin and prints, NUL-terminated, for each row
# of its Area table that gives source paths: the Area code, its area file and
# its patterns, one per line. The paths are the column headed "Paths",
# comma-separated gitignore patterns, anchored at the repo root here and with
# any backticks around them dropped. Rows are read as lib/trace-check.sh reads
# them.
IFS= read -r -d '' AREA_TABLE <<'PERL' || [ -n "$AREA_TABLE" ]   # 1 at EOF; empty fails
binmode STDIN;
binmode STDOUT;
my ($in_areas, $column);
while (my $line = <STDIN>) {
  $line =~ s/\r?\n\z//;
  if ($line =~ /^##\s/) {
    $in_areas = $line =~ /^##\s+Areas\s*$/;
    undef $column;
    next;
  }
  next unless $in_areas && $line =~ s/^\s*\|//;
  $line =~ s/\|\s*$//;
  my @cells = map { s/\A\s+|\s+\z//gr } split /(?<!\\)\|/, $line, -1;
  # A header is a row with a "Paths" cell that isn't an Area's own row, so
  # another table above the Area table doesn't hide it.
  if (@cells && $cells[0] !~ /^[a-z]{3}$/) {
    my ($at) = grep { lc $cells[$_] eq 'paths' } 0 .. $#cells;
    $column = $at if defined $at;
    next;
  }
  next unless defined $column && @cells > $column && @cells >= 3;
  my $file = $cells[2] =~ /^\[[^\]]*\]\(([^)\s]+)\)$/ ? $1 : $cells[2];
  $file =~ s{^\./}{};
  my @patterns = grep { length } map { s/\A[\s`]+|[\s`]+\z//gr } split /,/, $cells[$column];
  s{^(!?)/?}{$1/} for @patterns;
  print join("\0", $cells[0], "docs/requirements/$file", join("\n", @patterns)), "\0" if @patterns;
}
PERL

# Prints the PreToolUse deny JSON for the UTF-8 reason in $1.
IFS= read -r -d '' DENY_JSON <<'PERL' || [ -n "$DENY_JSON" ]   # 1 at EOF; empty fails
use JSON::PP;
use Encode qw(decode);
binmode STDOUT;
print JSON::PP->new->utf8->canonical->encode({
  hookSpecificOutput => {
    hookEventName            => 'PreToolUse',
    permissionDecision       => 'deny',
    permissionDecisionReason => decode('UTF-8', $ARGV[0]),
  },
});
PERL

deny() {
  perl -e "$DENY_JSON" "$1"
  exit 0
}

cwd=""
commits=0
steps=()   # "dir <path>", "nodir" and "commit", in order
messages=()
files=()
reuses=()
trailers=()
has_stdin=0
stdin_message=""
amend=0
no_edit=0
unseeable=0
unreadable=0
while IFS= read -r -d '' key && IFS= read -r -d '' value; do
  case "$key" in
    cwd) cwd="$value" ;;
    commit) commits=$((commits + 1)); steps+=(commit) ;;
    dir) steps+=("dir $value") ;;
    nodir) steps+=(nodir) ;;
    message) messages+=("$value") ;;
    file) files+=("$value") ;;
    reuse) reuses+=("$value") ;;
    trailer) trailers+=("$value") ;;
    stdin) has_stdin=1 stdin_message="$value" ;;
    amend) amend=1 ;;
    no_edit) no_edit=1 ;;
    unseeable) unseeable=1 ;;
    unreadable) unreadable=1 ;;
  esac
done < <(perl -e "$PARSE_INPUT" <<<"$input")
wait $!   # a parse failure must fail the hook, not read as "no commit"

[ "$commits" -gt 0 ] || exit 0

# On Windows, paths arrive as C:\... even under Git Bash.
to_posix() {
  if command -v cygpath >/dev/null 2>&1; then cygpath -u "$1"; else printf '%s' "$1"; fi
}
# Whether the current directory is in a repo that has adopted the workflow;
# sets repo_root.
adopted() {
  repo_root="$(git rev-parse --show-toplevel 2>/dev/null)" || return 1
  [ -f "$repo_root/docs/requirements/README.md" ]
}

# Walk each commit's steps from the session's directory. A commit whose
# directory can't be worked out is denied if the session is in an adopted repo;
# otherwise the check runs in the adopted repo a commit goes to, if any. An
# absolute path finds the way again.
session="$(to_posix "$cwd")"
cd "$session"
checked=""
known=1
for step in "${steps[@]}"; do
  case "$step" in
    commit)
      if [ "$known" -eq 0 ]; then
        cd "$session"
        ! adopted || deny "Drift check can't work out which directory this commit goes to. Commit with a literal path, such as git -C /path/to/repo commit -m \"…\"."
      elif [ -z "$checked" ] && adopted; then
        checked="$PWD" checked_root="$repo_root"
      fi
      cd "$session"
      known=1
      ;;
    nodir) known=0 ;;
    "dir ") ;;   # git -C "" stays put
    *)
      dir="${step#dir }"
      case "$dir" in
        /* | [A-Za-z]:[/\\]*) known=1 ;;
      esac
      if [ "$known" -eq 1 ]; then CDPATH='' cd -- "$(to_posix "$dir")" >/dev/null 2>&1 || known=0; fi
      ;;
  esac
done

# No adopted repo gets a commit: nothing to check.
[ -n "$checked" ] || exit 0
cd "$checked"
repo_root="$checked_root"

if [ "$unseeable" -eq 1 ]; then
  deny "Drift check can't see what this commit will include. Stage files with git add in a separate command, then run git commit -m \"…\" with no paths and no -a."
fi

deny_no_message() {
  deny "Drift check needs the commit message up front. Pass it with -m or -F (or -C / --no-edit)."
}
[ "$unreadable" -eq 0 ] || deny_no_message

# The commit message, from where git takes it: -m (several are joined as
# paragraphs), else -F, else -C, else HEAD's when amending. --no-edit alone
# has no message to read here. Anything else would open an editor, and
# Claude's Bash tool sets GIT_EDITOR=true, so the hook can't see the message.
# A file or commit that can't be read fails the hook, blocking the commit.
message=""
if [ "${#messages[@]}" -gt 0 ]; then
  for paragraph in "${messages[@]}"; do
    if [ -n "$message" ]; then message+=$'\n\n'; fi
    message+="$paragraph"
  done
elif [ "${#files[@]}" -gt 0 ]; then
  message_file="${files[-1]}"
  if [ "$message_file" = - ]; then
    [ "$has_stdin" -eq 1 ] || deny_no_message
    message="$stdin_message"
  else
    message="$(cat -- "$(to_posix "$message_file")")"
  fi
elif [ "${#reuses[@]}" -gt 0 ]; then
  reuse="${reuses[-1]}"
  case "$reuse" in -*) exit 1 ;; esac   # a revision, never an option
  message="$(git log -1 --format=%B "$reuse" --)"
elif [ "$amend" -eq 1 ]; then
  message="$(git log -1 --format=%B HEAD --)"
elif [ "$no_edit" -eq 0 ]; then
  deny_no_message
fi

# An amend replaces HEAD, so it's checked from HEAD's parent (or, for a root
# commit, the empty tree) to the index.
diff_base=()
if [ "$amend" -eq 1 ]; then
  if parent="$(git rev-parse -q --verify 'HEAD~1^{commit}')"; then
    diff_base=("$parent")
  else
    diff_base=("$(git hash-object -t tree /dev/null)")
  fi
fi

# The plugin's lib/. No dirname: each program start costs on Git Bash.
LIB="${BASH_SOURCE[0]%/*}"
[ "$LIB" != "${BASH_SOURCE[0]}" ] || LIB=.
LIB+=/../lib
REQ_CHECK="$LIB/req-check.sh"
# The rules for area files, test files and pattern matching, shared with the
# trace check.
. "$LIB/paths.sh"

# A staged area file req-check can't read (such as a heading it can't parse):
# the count failed, so the commit is denied with req-check's reason. Called
# from check_shalls; reads its staged_path (file number → repo path), and
# $scratch/req-check.err, where its req-check calls write stderr.
deny_unreadable_area() {
  local reason i
  reason="$(cat "$scratch/req-check.err")"
  for i in "${!staged_path[@]}"; do
    reason="${reason//"$scratch/index/$i:"/"${staged_path[$i]}:"}"
  done
  deny "Drift check can't count \"shall\"s in the staged area files ($reason). Fix the file and stage it again."
}

# Set by find_resolution. merge_parents: the commits being merged into HEAD,
# when this commit finishes a merge. resolution_found: 1 when git's automatic
# merge was computed, and then resolution holds the source paths and area files
# the resolution wrote.
merge_parents=()
resolution_found=0
resolution_sources=()
resolution_areas=()
attr_source=""   # the commit scratch_merge_git reads attributes from

# Makes an empty repo at $1 that borrows the checked repo's objects and uses
# its object format. Call it in a subshell, after clear_git_env.
borrow_repo() {
  local objects format init=(--template=)
  objects="$(git -C "$repo_root" rev-parse --path-format=absolute --git-path objects)"
  # Asked for only when it isn't the default, which a git too old to say has.
  format="$(git -C "$repo_root" rev-parse --show-object-format)"
  [ "$format" != sha256 ] || init+=(--object-format=sha256)
  clear_git_env
  # Chained: set -e is off when the caller tests the result.
  git init -q "${init[@]}" "$1" &&
    mkdir -p "$1/.git/objects/info" &&
    printf '%s\n' "$objects" > "$1/.git/objects/info/alternates"
}

# git in the scratch repo where the automatic merge is made. It reads no config
# from the checked repo or the machine, so only git's built-in merge drivers
# run, and it's the same on every OS. Attributes come from the commit in
# attr_source alone, never from what's staged or in the working tree (git before
# 2.41 ignores it and reads none, which is stricter).
scratch_merge_git() (
  clear_git_env
  GIT_ATTR_SOURCE="$attr_source" GIT_ATTR_NOSYSTEM=1 GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null \
    git -C "$scratch/merge" -c core.attributesFile=/dev/null -c core.ignoreCase=false "$@"
)

# The paths that differ between tree-ish $1 and tree $2, NUL-terminated.
tree_paths() {
  scratch_merge_git diff-tree -r -z --name-only --no-renames "$1" "$2"
}

# Fills merge_parents when this commit finishes a merge, and, for a merge of one
# branch whose automatic merge git can compute, the resolution. An octopus,
# unrelated histories and a git without `merge-tree --write-tree` (before 2.38)
# leave resolution_found at 0, so the commit gets the ordinary check. Anything
# else that goes wrong fails the hook.
find_resolution() {
  local file head parent ours theirs index_tree version auto path status=0 heads=()
  [ "$amend" -eq 0 ] || return 0   # git refuses to amend during a merge
  file="$(git -C "$repo_root" rev-parse --path-format=absolute --git-path MERGE_HEAD)"
  [ -f "$file" ] || return 0
  mapfile -t heads < "$file"
  [ "${#heads[@]}" -gt 0 ] || exit 1
  for head in "${heads[@]}"; do
    parent="$(git -C "$repo_root" rev-parse --verify "$head^{commit}")"
    merge_parents+=("$parent")
  done

  [ "${#merge_parents[@]}" -eq 1 ] || return 0   # an octopus
  theirs="${merge_parents[0]}"
  version="$(git version)"
  [[ "$version" =~ ^git\ version\ ([0-9]+)\.([0-9]+) ]] || exit 1
  if [ "${BASH_REMATCH[1]}" -lt 2 ] || { [ "${BASH_REMATCH[1]}" -eq 2 ] && [ "${BASH_REMATCH[2]}" -lt 38 ]; }; then
    return 0
  fi
  ours="$(git -C "$repo_root" rev-parse --verify 'HEAD^{commit}')"
  git -C "$repo_root" merge-base "$ours" "$theirs" >/dev/null || status=$?
  [ "$status" -ne 1 ] || return 0   # unrelated histories
  [ "$status" -eq 0 ] || exit 1
  index_tree="$(git -C "$repo_root" write-tree)"

  (borrow_repo "$scratch/merge")
  attr_source="$ours"
  # Exit 1 is a merge with conflicts, or an error that prints no tree. The
  # output is the merged tree, then each conflicted path.
  status=0
  scratch_merge_git merge-tree --write-tree -z --name-only --no-messages "$ours" "$theirs" \
    > "$scratch/auto-merge" || status=$?
  [ "$status" -le 1 ] || exit 1

  # A path in the resolution differs from the other branch and from the
  # automatic merge. A conflicted path has no automatic merge to match. An area
  # file must also differ from HEAD: the resolution has to have changed it.
  declare -A differs_from_auto=() differs_from_head=()
  {
    IFS= read -r -d '' auto
    while IFS= read -r -d '' path; do differs_from_auto["$path"]=1; done
  } < "$scratch/auto-merge"
  [[ "$auto" =~ ^[0-9a-f]+$ ]] || exit 1
  while IFS= read -r -d '' path; do
    differs_from_auto["$path"]=1
  done < <(tree_paths "$auto" "$index_tree")
  wait $!
  while IFS= read -r -d '' path; do
    differs_from_head["$path"]=1
  done < <(tree_paths "$ours" "$index_tree")
  wait $!
  while IFS= read -r -d '' path; do
    [ -n "${differs_from_auto["$path"]+set}" ] || continue
    if ! is_area_file "$path"; then
      resolution_sources+=("$path")
    elif [ -n "${differs_from_head["$path"]+set}" ]; then
      resolution_areas+=("$path")
    fi
  done < <(tree_paths "$theirs" "$index_tree")
  wait $!
  resolution_found=1
}

# Denies the commit when a requirement in a staged area file has more than one
# "shall", counted by lib/req-check.sh on the staged blob, unless the same ID
# has the same Statement in an area file at a base (HEAD, or HEAD's parent when
# amending, plus the other parents when finishing a merge): old violations the
# commit doesn't write don't block it.
check_shalls() {
  local path file id n=0 status=0 findings
  declare -A deleted=()
  while IFS= read -r -d '' path; do
    deleted["$path"]=1
  done < <(git -C "$repo_root" -c core.quotePath=false diff --cached --name-only -z --no-renames --diff-filter=D "${diff_base[@]+"${diff_base[@]}"}" --)
  wait $!
  local staged=() staged_path=()
  mkdir "$scratch/index"
  for path in "${staged_areas[@]}"; do
    [ -z "${deleted["$path"]+set}" ] || continue
    n=$((n + 1))
    git -C "$repo_root" cat-file blob ":$path" > "$scratch/index/$n"
    staged+=("$scratch/index/$n")
    staged_path[$n]="$path"
  done
  [ "${#staged[@]}" -gt 0 ] || return 0
  findings="$(bash "$REQ_CHECK" "${staged[@]}" 2>"$scratch/req-check.err")" || status=$?
  [ "$status" -ne 0 ] || return 0
  [ "$status" -eq 1 ] || deny_unreadable_area

  # Each staged Statement, by file number and ID. An ID twice in one file
  # never matches the base, so neither copy passes as unchanged.
  local statement
  declare -A staged_statement=()
  while IFS= read -r -d '' file && IFS= read -r -d '' id && IFS= read -r -d '' statement; do
    if [ -n "${staged_statement["${file##*/} $id"]+set}" ]; then statement=$'\n'duplicate; fi
    staged_statement["${file##*/} $id"]="$statement"
  done < <(bash "$REQ_CHECK" --statements "${staged[@]}" 2>"$scratch/req-check.err")
  wait $! || deny_unreadable_area

  # Every Statement in the bases' area files, by ID and text, so a requirement
  # moved unchanged between files isn't a change. A base whose area files
  # can't be read counts as having none: stricter, never looser.
  local base bases=() mode type object k=0 b=0 base_files=()
  declare -A base_statement=()
  if [ "$amend" -eq 1 ]; then
    bases=("${diff_base[0]}")
  elif git -C "$repo_root" rev-parse -q --verify 'HEAD^{commit}' >/dev/null; then
    bases=(HEAD)
  fi
  bases+=("${merge_parents[@]+"${merge_parents[@]}"}")
  for base in "${bases[@]+"${bases[@]}"}"; do
    b=$((b + 1)) k=0 base_files=()
    mkdir "$scratch/base-$b"
    while IFS=$' \t' read -r -d '' mode type object path; do
      is_area_file "$path" && [ "$type" = blob ] || continue
      k=$((k + 1))
      git -C "$repo_root" cat-file blob "$object" > "$scratch/base-$b/$k"
      base_files+=("$scratch/base-$b/$k")
    done < <(git -C "$repo_root" -c core.quotePath=false ls-tree -z "$base" -- docs/requirements/)
    wait $!
    [ "${#base_files[@]}" -gt 0 ] || continue
    bash "$REQ_CHECK" --statements "${base_files[@]}" > "$scratch/base-$b.statements" 2>/dev/null || continue
    while IFS= read -r -d '' file && IFS= read -r -d '' id && IFS= read -r -d '' statement; do
      base_statement["$id"$'\n'"$statement"]=1
    done < "$scratch/base-$b.statements"
  done

  local list="" line count
  while IFS= read -r line; do
    [[ "$line" =~ ^(.*):\ (req-[a-z]{3}-[0-9]+):\ ([0-9]+)\ \"shall\"s$ ]] || exit 1
    file="${BASH_REMATCH[1]##*/}" id="${BASH_REMATCH[2]}" count="${BASH_REMATCH[3]}"
    [ -n "${staged_statement["$file $id"]+set}" ] || exit 1
    [ -z "${base_statement["$id"$'\n'"${staged_statement["$file $id"]}"]+set}" ] || continue
    [ -z "$list" ] || list+="; "
    list+="${staged_path[$file]}: $id: $count \"shall\"s"
  done <<< "$findings"
  [ -n "$list" ] || return 0
  deny "Drift check: a requirement this commit adds or rewrites has more than one \"shall\" ($list). Split it into requirements with one \"shall\" each; error or rejection behaviour is its own requirement."
}

TRACE_CHECK="$LIB/trace-check.sh"

# Denies the commit when the index has a broken trace (lib/trace-check.sh)
# that no base has (HEAD, or HEAD's parent when amending, plus the other parents
# when finishing a merge): breakage the commit doesn't add doesn't block it. The
# trace check decides whether the staged files can change a trace at all. A
# trace check error on the index denies; one on a base counts as no findings
# there: stricter, never looser.
check_traces() {
  local index_tree base_tree status=0 findings line list=""
  index_tree="$(git -C "$repo_root" write-tree)"
  if [ "$amend" -eq 1 ]; then
    base_tree="${diff_base[0]}"
  elif ! base_tree="$(git -C "$repo_root" rev-parse -q --verify 'HEAD^{tree}')"; then
    base_tree="$(git hash-object -t tree /dev/null)"
  fi

  findings="$(cd "$repo_root" && bash "$TRACE_CHECK" "$index_tree" "$base_tree" \
    "${merge_parents[@]+"${merge_parents[@]}"}" 2> "$scratch/trace.err")" || status=$?
  [ "$status" -ne 0 ] || return 0
  # Exit 1 always comes with findings; without any it's an error, not a pass.
  if [ "$status" -ne 1 ] || [ -z "$findings" ]; then
    deny "Drift check can't run the trace check on the staged files ($(cat "$scratch/trace.err")). Fix the cause and stage it again."
  fi

  while IFS= read -r line; do
    [ -z "$list" ] || list+="; "
    list+="$line"
  done <<< "$findings"
  deny "Drift check: this commit breaks a trace between docs/requirements/ and the tests ($list). Fix each one in this same commit: point the Verification at the test's current path and name, cite a live Requirement ID, put one in a new test's name, or give an implemented requirement a test. No trailer overrides this."
}

# The staged files (against HEAD, or HEAD's parent when amending), sorted into
# area files and source files. A rename counts under both names, so moving a
# source file to an exempt path doesn't drop it from the check.
staged_areas=()
staged_sources=()
while IFS= read -r -d '' path; do
  if is_area_file "$path"; then staged_areas+=("$path"); else staged_sources+=("$path"); fi
done < <(git -C "$repo_root" -c core.quotePath=false diff --cached --name-only -z --no-renames "${diff_base[@]+"${diff_base[@]}"}" --)
wait $!

scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT

# The test-file patterns live in lib/test-patterns.gitignore, shared with the
# trace check; a missing or unreadable file denies rather than dropping the
# exemption silently.
if ! test_patterns="$(read_test_patterns)"; then
  deny "Drift check can't read its test-file patterns (lib/test-patterns.gitignore in the plugin). Reinstall the plugin."
fi

new_matcher "$scratch"

# Which sources need answering, and which area files answer for them: the staged
# ones, or, when the resolution of a merge was found, only what it wrote. The
# "shall" and trace checks read the staged files either way.
find_resolution
if [ "$resolution_found" -eq 1 ]; then
  subject="this merge's resolution"
  sources=("${resolution_sources[@]+"${resolution_sources[@]}"}")
  answering=("${resolution_areas[@]+"${resolution_areas[@]}"}")
else
  subject="this commit"
  sources=("${staged_sources[@]+"${staged_sources[@]}"}")
  answering=("${staged_areas[@]+"${staged_areas[@]}"}")
fi

if [ "${#staged_areas[@]}" -gt 0 ]; then check_shalls; fi
check_traces
[ "${#sources[@]}" -gt 0 ] || exit 0

readme=docs/requirements/README.md

# The tree that holds what the commit builds on: HEAD, or HEAD's parent when
# amending; empty before the first commit.
table_base=""
if [ "$amend" -eq 1 ]; then
  table_base="${diff_base[0]}"
elif git -C "$repo_root" rev-parse -q --verify 'HEAD^{commit}' >/dev/null; then
  table_base=HEAD
fi

# Writes the Area table's records (AREA_TABLE) of the README at tree $1, or of
# the staged one when $1 is empty, to the file $2: nothing when there is no
# README there. Any other failure to read it fails the hook.
read_table() {
  local listed
  if [ -n "$1" ]; then
    listed="$(git -C "$repo_root" ls-tree --name-only --full-tree "$1" -- "$readme")"
  else
    listed="$(git -C "$repo_root" ls-files -- "$readme")"
  fi
  : > "$2"
  [ -n "$listed" ] || return 0
  git -C "$repo_root" cat-file blob "$1:$readme" > "$scratch/readme"
  perl -e "$AREA_TABLE" < "$scratch/readme" > "$2"
}

# The sources HEAD doesn't have: the ones the commit adds and, finishing a
# merge, those another parent added.
declare -A new_path=()
while IFS= read -r -d '' path; do
  new_path["$path"]=1
done < <(git -C "$repo_root" -c core.quotePath=false diff --cached --name-only -z --no-renames --diff-filter=A "${diff_base[@]+"${diff_base[@]}"}" --)
wait $!
for parent in "${merge_parents[@]+"${merge_parents[@]}"}"; do
  while IFS= read -r -d '' path; do
    new_path["$path"]=1
  done < <(git -C "$repo_root" diff-tree -r -z --name-only --no-renames --diff-filter=A HEAD "$parent")
  wait $!
done

old_sources=()
new_sources=()
for path in "${sources[@]}"; do
  if [ -n "${new_path["$path"]+set}" ]; then new_sources+=("$path"); else old_sources+=("$path"); fi
done

: > "$scratch/base-table"
: > "$scratch/staged-table"
if [ -n "$table_base" ] && [ "${#old_sources[@]}" -gt 0 ]; then read_table "$table_base" "$scratch/base-table"; fi
if [ "${#new_sources[@]}" -gt 0 ]; then read_table "" "$scratch/staged-table"; fi

# Whether a table read so far holds an Area's paths.
has_area_paths() { [ -s "$scratch/base-table" ] || [ -s "$scratch/staged-table" ]; }

# With no Area claiming anything, any area file answers for any source.
has_area_paths || [ "${#answering[@]}" -eq 0 ] || exit 0

# The sources the commit takes out of the index (removed), and each rename among
# them (renamed_from, renamed_to), as git's own rename detection pairs them,
# whatever the repo's config says. Finishing a merge, another parent's files
# count too, and only what the resolution wrote.
declare -A removed=() is_source=()
renamed_from=()
renamed_to=()
if has_area_paths; then
  for path in "${sources[@]}"; do is_source["$path"]=1; done
  bases=("${diff_base[@]+"${diff_base[@]}"}")
  [ "${#bases[@]}" -gt 0 ] || bases=("")
  [ "$resolution_found" -eq 0 ] || bases=("" "${merge_parents[@]}")
  for base in "${bases[@]}"; do
    while IFS= read -r -d '' status && IFS= read -r -d '' path; do
      to=""
      [[ "$status" != R* ]] || IFS= read -r -d '' to
      [ -n "${is_source["$path"]+set}" ] || continue
      [ -z "${removed["$path"]+set}" ] || continue
      removed["$path"]=1
      if [ -n "$to" ] && [ -n "${is_source["$to"]+set}" ]; then
        renamed_from+=("$path")
        renamed_to+=("$to")
      fi
    done < <(git -C "$repo_root" diff --cached -M50% -l0 --no-rename-empty --name-status -z --diff-filter=DR ${base:+"$base"} --)
    wait $!
  done
  # The staged table says what's left, and may not be read yet.
  if [ "${#removed[@]}" -gt 0 ] && [ "${#new_sources[@]}" -eq 0 ]; then read_table "" "$scratch/staged-table"; fi
fi

# Whether ID $1 heads an active requirement in an area file at $2: a commit, or
# --cached for the staged files.
has_requirement() {
  git -C "$repo_root" grep -q -w -E -e "^### $1" "$2" -- \
    ':(glob)docs/requirements/*.md' ':!docs/requirements/README.md' 2>/dev/null
}

# Drop exempt files: ones that can't change behaviour.
DEFAULT_EXEMPT="# Tests
$test_patterns"'
# Lockfiles
*.lock
package-lock.json
pnpm-lock.yaml
uv.lock
Cargo.lock
go.sum
# Docs
*.md
/docs/**
/.scratch/**
# Plumbing
.gitignore
.gitattributes
.editorconfig
/.github/**
/.claude/**
LICENSE*'

# Prints, NUL-terminated, the sources that match the gitignore patterns in $1.
matching_sources() {
  printf '%s\0' "${sources[@]}" | matching_paths "$scratch" "$1"
}

declare -A exempt=()
add_exempt() {
  while IFS= read -r -d '' path; do
    exempt["$path"]=1
  done < <(matching_sources "$1")
  wait $!
}
add_exempt "$DEFAULT_EXEMPT"

# The repo's own patterns, matched separately so that a negation there can't
# re-include a default: they add to the defaults, never replace them. Read from
# HEAD, not the index, so a commit can't exempt its own files.
if drift_ignore="$(git -C "$repo_root" show HEAD:docs/requirements/.drift-ignore 2>/dev/null)"; then
  add_exempt "$drift_ignore"
fi

checked_sources=()
for path in "${sources[@]}"; do
  [ -n "${exempt["$path"]+set}" ] || checked_sources+=("$path")
done

# What each Area owns among the checked sources: owner_code, owner_file and
# owner_sources, one entry for each Area and area file.
owner_code=()
owner_file=()
owner_count=()
owner_shown=()
declare -A owner_at=()
declare -A claimed=()   # path → an Area that claims it
# claim <records> <path>...: files the paths under the Areas whose patterns in
# the records match them.
claim() {
  local table="$1" code file patterns path i
  shift
  [ $# -gt 0 ] || return 0
  while IFS= read -r -d '' code && IFS= read -r -d '' file && IFS= read -r -d '' patterns; do
    while IFS= read -r -d '' path; do
      [ -z "${exempt["$path"]+set}" ] || continue
      i="${owner_at["$code $file"]-}"
      if [ -z "$i" ]; then
        i="${#owner_code[@]}"
        owner_at["$code $file"]="$i"
        owner_code[i]="$code" owner_file[i]="$file" owner_count[i]=0 owner_shown[i]=""
      fi
      claimed["$path"]="$code"
      owner_count[i]=$((owner_count[i] + 1))
      case "${owner_count[i]}" in
        1) owner_shown[i]="$path" ;;
        2) owner_shown[i]+=", $path" ;;
      esac
    done < <(printf '%s\0' "$@" | matching_paths "$scratch" "$patterns")
    wait $!
  done < "$table"
}
claim "$scratch/base-table" "${old_sources[@]+"${old_sources[@]}"}"
claim "$scratch/staged-table" "${new_sources[@]+"${new_sources[@]}"}"

# Stale paths. No trailer answers for these: only the table does.
stale=""
add_stale() {
  [ -z "$stale" ] || stale+="; "
  stale+="$1"
}
if [ "${#removed[@]}" -gt 0 ]; then
  # A path the staged table still gives that matched a file the commit removes,
  # and matches none now. One that matched nothing before matches no removed file.
  # Each path is matched with the cell's later `!` patterns, which narrow it.
  git -C "$repo_root" ls-files -z > "$scratch/index-paths"
  while IFS= read -r -d '' code && IFS= read -r -d '' file && IFS= read -r -d '' patterns; do
    mapfile -t cell <<< "$patterns"
    for i in "${!cell[@]}"; do
      pattern="${cell[i]}"
      [[ "$pattern" != '!'* ]] || continue
      narrowed="$pattern"
      for later in "${cell[@]:i+1}"; do
        [[ "$later" != '!'* ]] || narrowed+=$'\n'"$later"
      done
      printf '%s\0' "${!removed[@]}" | matching_paths "$scratch" "$narrowed" > "$scratch/matched"
      [ -s "$scratch/matched" ] || continue
      matching_paths "$scratch" "$narrowed" < "$scratch/index-paths" > "$scratch/matched"
      [ -s "$scratch/matched" ] || add_stale "$code's path $pattern matches no file"
    done
  done < "$scratch/staged-table"
fi
moved=0
for i in "${!renamed_from[@]}"; do
  from="${renamed_from[i]}" to="${renamed_to[i]}"
  [ -n "${claimed["$from"]+set}" ] && [ -z "${claimed["$to"]+set}${exempt["$to"]+set}" ] || continue
  moved=$((moved + 1))
  [ "$moved" -gt 2 ] || add_stale "$from (${claimed["$from"]}) moved to $to, which no Area claims"
done
[ "$moved" -le 2 ] || add_stale "+$((moved - 2)) more moved"
[ -z "$stale" ] ||
  deny "Drift check: $subject leaves Area paths stale: $stale. Update the Paths column of the Area table in $readme in this same commit: change or drop a path that matches no file, and add a moved file's new path to an Area. No trailer overrides this."

[ "${#checked_sources[@]}" -gt 0 ] || exit 0

# The Areas whose file the commit doesn't change.
declare -A answered_by_file=()
for path in "${answering[@]+"${answering[@]}"}"; do
  answered_by_file["$path"]=1
done
unanswered=()
for i in "${!owner_code[@]}"; do
  [ -n "${answered_by_file["${owner_file[i]}"]+set}" ] || unanswered+=("$i")
done
if [ "${#unanswered[@]}" -eq 0 ] && [ "${#answering[@]}" -gt 0 ]; then exit 0; fi

# Whether a trailer answers for the source no Area claims, and for which Areas.
trailed=0
declare -A covered=()
trailer_status=0
trailer_lines="$(printf '%s' "$message" | perl -e "$TRAILER_CHECK" -- "${trailers[@]+"${trailers[@]}"}")" || trailer_status=$?
case "$trailer_status" in
  0) exit 0 ;;
  1) ;;
  2) deny "The Requirements trailer must be in one of the message's closing paragraphs (trailer lines only, with no prose after them) and give a reason of at least three words: \"Requirements: unchanged — <reason>\", or \"Requirements: unchanged (xxx) — <reason>\" for one Area." ;;
  3) deny "The restored trailer must be in one of the message's closing paragraphs (trailer lines only, with no prose after them) and name a Requirement ID: \"Requirements: restored — req-xxx-nnn\"." ;;
  10)
    trailed=1
    # Each ID must head an active (not retired) requirement in an area file at
    # HEAD, so a commit can't vouch for a requirement it adds itself. Finishing
    # a merge: at HEAD or another parent, and still in the staged files.
    while read -r kind id; do
      if [ "$kind" = unchanged ]; then covered["$id"]=1; continue; fi
      found=0
      for base in HEAD "${merge_parents[@]+"${merge_parents[@]}"}"; do
        if has_requirement "$id" "$base"; then found=1; break; fi
      done
      if [ "${#merge_parents[@]}" -gt 0 ] && ! has_requirement "$id" --cached; then found=0; fi
      [ "$found" -eq 1 ] ||
        deny "The restored trailer names $id, which is not an active requirement in docs/requirements/. Name the requirement the fix restores."
      code="${id#req-}"
      covered["${code%-*}"]=1
    done <<< "$trailer_lines"
    ;;
  *) exit 1 ;;
esac

# An Area still to answer denies the commit. With none, a trailer answers for
# the unclaimed source.
list=""
for i in "${unanswered[@]+"${unanswered[@]}"}"; do
  [ -z "${covered["${owner_code[i]}"]+set}" ] || continue
  [ -z "$list" ] || list+="; "
  list+="${owner_code[i]} (${owner_shown[i]}"
  [ "${owner_count[i]}" -le 2 ] || list+=", +$((owner_count[i] - 2)) more"
  list+=") needs ${owner_file[i]}"
done
[ -z "$list" ] ||
  deny "Drift check: $subject changes source files of Areas that haven't answered: $list. Update the affected requirement in each of those files in this same commit, or, if the Area's observable behaviour doesn't change, end the message with the trailer \"Requirements: unchanged (xxx) — <reason>\", one for each Area (without \"(xxx)\" it covers every Area); if it fixes code to match an existing requirement, \"Requirements: restored — req-xxx-nnn\"."
[ "$trailed" -eq 0 ] || exit 0

source_summary="${checked_sources[0]}"
if [ "${#checked_sources[@]}" -ge 2 ]; then source_summary+=", ${checked_sources[1]}"; fi
if [ "${#checked_sources[@]}" -gt 2 ]; then source_summary+=", +$((${#checked_sources[@]} - 2)) more"; fi

deny "Drift check: $subject changes source files ($source_summary) but no Requirements area file in docs/requirements/. Update the affected requirement in this same commit, or, if observable behaviour doesn't change, end the message with the trailer \"Requirements: unchanged — <reason>\"; if it fixes code to match an existing requirement, \"Requirements: restored — req-xxx-nnn\"."
