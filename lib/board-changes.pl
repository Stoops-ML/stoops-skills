# Whether the Ticket board's page is behind the tickets, in any Component. Run from the repo's
# root, which has a page: exit 0 when it is, 1 when it isn't. lib/board-rewrite.sh runs it, and
# loads it into the perl process that times a rewrite, so that both go by the same rules.
#
# Under a .scratch/ (links followed, to three levels, less .scratch/.status) a directory or *.md
# file whose last change came after the page was written is a change. Directories count since
# they change when a file in them is added, renamed or deleted, and the time is that of the last
# change of any kind (ctime), since a file copied over another can bring an old modification
# time with it.
#
# The root's .scratch/ is always looked in. To find the Components' without reading the whole
# repo at every look, .scratch/.status/watch lists, as NUL-ended "<kind> <path>" records:
#   t <time>          when the list was last brought up to date
#   d <dir>           a directory that could come to hold a Component
#   s <time> <dir>    a Component's .scratch/, and when it was found (0 with a new list)
#   x <dir>           not searched: a repo of its own (a worktree too)
#   g <file>          a file of ignore patterns
# A look stats those, and reads a directory only when it has changed since the list was brought
# up to date: that is where a new Component appears, and only then is git asked what is ignored.
# Changed or deleted ignore patterns have the whole list made again. Installed dependencies are never
# searched.
use strict;
use warnings;
use Time::HiRes ();

my $page = ".scratch/.status/index.html";
my $list = ".scratch/.status/watch";
my %skipped = map { $_ => 1 } qw(. .. .git node_modules bower_components);
# A file's time can be a moment behind the clock, so a look goes back this far before the last one.
my $slack = 0.1;

# A listed directory or file is no link, and lstat costs half what stat does on Windows: a look
# is mostly this, once for each folder of the repo.
sub changed_at { (Time::HiRes::lstat $_[0])[10] }

sub scratch_changed {   # scratch_changed <.scratch dir> <since>
  my ($scratch, $since) = @_;
  my @look = ([$scratch, 0]);
  while (my $at = shift @look) {
    my ($path, $depth) = @$at;
    my @stat = Time::HiRes::stat $path or next;
    my $is_dir = -d _;
    return 1 if ($is_dir || $path =~ /\.md\z/) && $stat[10] > $since;
    next unless $is_dir && $depth < 3 && opendir(my $dir, $path);
    for (readdir $dir) {
      next if $_ eq "." || $_ eq "..";
      push @look, ["$path/$_", $depth + 1] unless "$path/$_" eq ".scratch/.status";
    }
  }
  0
}

# A listed .scratch/ that is no longer there was taken after the page was written when what is
# left of the path to it has changed since.
sub scratch_gone {   # scratch_gone <.scratch dir> <since>
  my ($path, $since) = @_;
  until (-e $path) { $path =~ s{/[^/]*\z}{} or $path = "." }
  (changed_at($path) // 0) > $since
}

# The list, as ($time, \%dirs, \%scratches, \%excluded, \%patterns), or nothing without one.
sub read_list {
  open my $in, "<:raw", $list or return;
  local $/ = "\0";
  my ($time, %dirs, %scratches, %excluded, %patterns);
  while (my $record = <$in>) {
    chomp $record;
    my ($kind, $rest) = split / /, $record, 2;
    if ($kind eq "t") { $time = $rest }
    elsif ($kind eq "d") { $dirs{$rest} = 1 }
    elsif ($kind eq "s") { my ($found, $dir) = split / /, $rest, 2; $scratches{$dir} = $found }
    elsif ($kind eq "x") { $excluded{$rest} = 1 }
    elsif ($kind eq "g") { $patterns{$rest} = 1 }
  }
  defined $time ? ($time, \%dirs, \%scratches, \%excluded, \%patterns) : ()
}

sub write_list {   # write_list <time> <dirs> <scratches> <excluded> <patterns>
  my ($time, $dirs, $scratches, $excluded, $patterns) = @_;
  my $whole = "$list.$$";
  open my $out, ">:raw", $whole or return;
  print $out map { "$_\0" } "t $time", (map { "d $_" } keys %$dirs), (map { "s $scratches->{$_} $_" } keys %$scratches),
    (map { "x $_" } keys %$excluded), (map { "g $_" } keys %$patterns);
  close $out and rename $whole, $list or unlink $whole;
}

# What `git ls-files -z <options>` prints, or nothing when git can't say.
sub git_files {
  open my $git, "-|:raw", qw(git ls-files -z), @_ or return;
  local $/ = "\0";
  my @paths = <$git>;
  close $git or return;
  chomp @paths;
  \@paths
}

# Brings the list up to date, making it when there is none, and returns whether a Component's
# .scratch/ it didn't have holds something the page, written at $since, may not show.
sub look_around {   # look_around <since> <now> <the list as read_list returns it, or nothing>
  my ($since, $now, $time, $dirs, $scratches, $excluded, $patterns) = @_;
  my $listed = defined $time;
  my %known = $listed ? %$scratches : ();
  # Without a list, or with ignore patterns changed or deleted, it is made from the root down.
  my $remake = !$listed || grep { (changed_at($_) // 9**9**9) > $time - $slack } keys %$patterns;
  ($dirs, $scratches, $excluded, $patterns) = ({}, {}, {}, {}) if $remake;
  my @walk = $remake ? "." : grep { (changed_at($_) // 9**9**9) > $time - $slack } keys %$dirs;
  return 0 unless @walk;

  # git names what it ignores, a folder ignored as a whole with a `/`. When the whole repo is to
  # be read it names the files too, so that none of those has to be asked whether it is a folder.
  my $ignored = git_files(qw(--others --ignored --exclude-standard --directory)) or return 0;
  my %ignored = map { m{\A(.*)/\z}s ? ($1 => 1) : () } @$ignored;
  my %file;
  if ($remake) {
    my $files = git_files(qw(--cached --others --exclude-standard)) or return 0;
    @file{grep({ !m{/\z} } @$ignored), @$files} = ();
  }
  $patterns->{$_} = 1 for grep { -f } ".gitignore", ".git/info/exclude";
  # What was not searched is looked at afresh once it has gone: its name may be used again.
  delete @$excluded{grep { !-e } keys %$excluded};
  my @new;   # the .scratch/ directories that weren't listed
  my %seen;
  while (@walk) {
    my $dir = shift @walk;
    next if $seen{$dir}++;
    my $under = $dir eq "." ? "" : "$dir/";
    # Gone, or a repo of its own now: it and all below it leave the list.
    my @names;
    if (opendir my $handle, $dir) { @names = readdir $handle }
    my $nested = $dir ne "." && grep { $_ eq ".git" } @names;
    if ($nested || !@names) {
      for my $set ($dirs, $scratches, $patterns) { delete @$set{grep { index($_, $under) == 0 } keys %$set} }
      delete $dirs->{$dir};
      $excluded->{$dir} = 1 if $nested;
      next;
    }
    $dirs->{$dir} = 1;
    for my $name (@names) {
      next if $skipped{$name} || ($dir eq "." && $name eq ".scratch");
      my $path = "$under$name";
      if ($name eq ".gitignore") { $patterns->{$path} = 1; next }
      next if exists $file{$path} || $ignored{$path} || -l $path || !-d _;
      if ($name eq ".scratch") {
        next if exists $scratches->{$path};
        $scratches->{$path} = $known{$path} // ($listed ? $now : 0);
        push @new, $path unless exists $known{$path};
      } elsif (!$dirs->{$path} && !$excluded->{$path}) {
        push @walk, $path;
      }
    }
  }
  # Listed earlier and ignored since.
  for my $set ($dirs, $scratches) { delete @$set{grep { $ignored{$_} } keys %$set} }
  write_list($now, $dirs, $scratches, $excluded, $patterns);
  grep { $scratches->{$_} > $since || scratch_changed($_, $since) } @new
}

sub board_changed {
  my $since = (Time::HiRes::stat $page)[9] // return 0;
  return 1 if scratch_changed(".scratch", $since);
  my $now = Time::HiRes::time();
  my @list = read_list();
  if (@list) {
    my $scratches = $list[2];
    for my $scratch (keys %$scratches) {
      return 1 if -d $scratch ? $scratches->{$scratch} > $since || scratch_changed($scratch, $since) : scratch_gone($scratch, $since);
    }
  }
  look_around($since, $now, @list) ? 1 : 0
}

exit(board_changed() ? 0 : 1) unless caller;
1;
