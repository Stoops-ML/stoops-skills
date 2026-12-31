# Run by the drift check (hooks/drift-check.sh) as perl -e.
#
# Reads a requirements README on stdin and prints, NUL-terminated, for each row
# of its Area table that gives source paths: the Area code, its area file and
# its patterns, one per line. The paths are the column headed "Paths",
# comma-separated gitignore patterns, anchored at the repo root here and with
# any backticks around them dropped. Rows are read as lib/trace-check.sh reads
# them.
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
# end of program
