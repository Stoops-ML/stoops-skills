# Run by the drift check (hooks/drift-check.sh) as perl -e.
#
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
# end of program
