# The requirements reader: what the requirements files say, parsed here and
# nowhere else. It reads text it is given and opens no file, so a caller reads
# from the working tree or from git's objects as it needs. lib/req-check.sh and
# lib/trace-check.sh load it into their perl with require. hooks/drift-check.sh
# puts this text ahead of each program it gives perl -e, so it must end with the
# "# end of program" line, which also shows the hook the file isn't cut short.
#
# ReqReader::areas($readme_text, $dir): the rows of the README's Area table, in
# table order, each { code, file, patterns }. $dir is the README's Component
# folder, ending in "/", or "" or left out for the root's. file is the repo path
# of the area file. patterns are the gitignore patterns in the column headed
# "Paths", comma-separated, anchored at the README's own folder ($dir) here and
# with any backticks around them dropped; empty for a row with none. A later row
# for a code wins.
#
# ReqReader::table_error($readme_text): for a Component's README, which holds
# its Area table alone, undef or why the table can't be trusted: areas() skips
# what it can't read, so a broken table would claim nothing.
#
# ReqReader::requirements($area_file_text): returns (\@requirements, $error),
# the requirements in the order of their headings, each
#   id            req-xxx-nnn
#   struck        true when the heading is struck through
#   retired       true when struck, or the status is "retired"
#   status        the first `- Status:` value between the heading and the next
#                 heading, trimmed ("" when missing)
#   verification  the same for `- Verification:`, as written
#   statement     the text between the heading and the first `- Status:` line or
#                 next heading, outer whitespace trimmed; missing when struck
#   shalls        the whole-word, case-insensitive "shall"s in the statement
#   complete      true once the next heading or the end of the text is reached
# $error is undef, or "<line number>: <reason>" for the first line that can't be
# parsed. Reading stops there: the requirements before it are returned, and one
# it cut off has no complete, and no statement unless that had already ended.
package ReqReader {
  use strict;
  use warnings;

  sub trim { my $v = shift; $v =~ s/\A\s+|\s+\z//g; return $v }

  sub lines { return map { s/\r?\n\z//r } split /^/, shift }

  # The cells of a table row, or an empty list for a line that isn't one.
  sub cells {
    my $line = shift;
    return () unless $line =~ s/^\s*\|//;
    $line =~ s/\|\s*$//;
    return map { trim($_) } split /(?<!\\)\|/, $line, -1;
  }

  # The file an Area table's File cell names, linked or not.
  sub cell_file {
    my $cell = shift;
    my $file = $cell =~ /^\[[^\]]*\]\(([^)\s]+)\)$/ ? $1 : $cell;
    $file =~ s{^\./}{};
    return $file;
  }

  sub table_error {
    my ($text) = @_;
    return "contains a NUL byte" if $text =~ /\0/;
    my @lines = lines($text);
    my $separator = sub { my @cells = cells(shift // ""); @cells && !grep { !/^:?-+:?$/ } @cells };
    my ($in_areas, $found);
    for my $i (0 .. $#lines) {
      my $line = $lines[$i];
      my $bad = "line " . ($i + 1) . ": ";
      return $bad . "a merge conflict marker" if $line =~ /^(?:<{7}|>{7})/;
      if ($line =~ /^##\s/) {
        $in_areas = $line =~ /^##\s+Areas\s*$/;
        $found ||= $in_areas;
        next;
      }
      next unless $in_areas;
      my @cells = cells($line);
      if (!@cells) {
        return $bad . "a table row must start with \"|\"" if $line =~ /(?<!\\)\|/;
        next;
      }
      # A separator, or the header above one.
      next if $separator->($line) || $separator->($lines[$i + 1]);
      return $bad . "cannot parse Area row: $line"
        unless @cells >= 3 && $cells[0] =~ /^[a-z]{3}$/ && cell_file($cells[2]) =~ /^[^\/]+\.md$/
          && cell_file($cells[2]) ne "README.md";
    }
    return $found ? undef : "no \"## Areas\" section";
  }

  sub areas {
    my ($text, $dir) = @_;
    $dir //= "";
    my (@areas, $in_areas, $column);
    for my $line (lines($text)) {
      if ($line =~ /^##\s/) {
        $in_areas = $line =~ /^##\s+Areas\s*$/;
        undef $column;
        next;
      }
      next unless $in_areas;
      my @cells = cells($line);
      next unless @cells;
      # A header is a row with a "Paths" cell that isn't an Area's own row, so
      # another table above the Area table doesn't hide it.
      if ($cells[0] !~ /^[a-z]{3}$/) {
        my ($at) = grep { lc $cells[$_] eq "paths" } 0 .. $#cells;
        $column = $at if defined $at;
        next;
      }
      next unless @cells >= 3;
      my $file = cell_file($cells[2]);
      my @patterns;
      if (defined $column && @cells > $column) {
        @patterns = grep { length } map { s/\A[\s`]+|[\s`]+\z//gr } split /,/, $cells[$column];
        s{^(!?)/?}{$1/} for @patterns;
      }
      push @areas, { code => $cells[0], file => "${dir}docs/requirements/$file", patterns => \@patterns };
    }
    return @areas;
  }

  sub requirements {
    my ($text) = @_;
    my (@requirements, $error);
    my $req;   # the requirement being read, until the next heading
    my $open;  # the same one while its statement is being read
    my $end_statement = sub {
      $open->{statement} = trim($open->{statement}) if $open;
      undef $open;
    };
    my $end_requirement = sub {
      $end_statement->();
      $req->{complete} = 1 if $req;
      undef $req;
    };
    my $number = 0;
    for my $line (lines($text)) {
      $number++;
      if ($line =~ /\0/) { $error = "$number: contains a NUL byte"; last }
      if ($req) {   # read alongside the statement rules below, never instead of them
        $req->{status} //= trim($1) if $line =~ /^- Status:(.*)/;
        $req->{verification} //= trim($1) if $line =~ /^- Verification:(.*)/;
      }
      if ($line =~ /^\s*#+\s*(?:~~\s*)?req-/i) {
        $end_requirement->();
        if ($line =~ /^### ~~(req-[a-z]{3}-[0-9]+)~~: \S/) {
          push @requirements, $req = { id => $1, struck => 1 };
        } elsif ($line =~ /^### (req-[a-z]{3}-[0-9]+): \S/) {
          push @requirements, $req = $open = { id => $1, struck => 0, statement => "", shalls => 0 };
        } else {
          $error = "$number: cannot parse requirement heading: $line";
          last;
        }
      } elsif ($line =~ /^#{1,6}\s/) {
        $end_requirement->();
      } elsif ($line =~ /^- Status:/) {
        $end_statement->();
      } elsif ($open) {
        $open->{statement} .= "$line\n";
        $open->{shalls}++ while $line =~ /\bshall\b/gi;
      }
    }
    $end_requirement->() unless defined $error;
    delete $open->{statement} if $open;   # cut off by the error
    for my $r (@requirements) {
      $r->{status} //= "";
      $r->{verification} //= "";
      $r->{retired} = $r->{struck} || $r->{status} eq "retired";
    }
    return (\@requirements, $error);
  }
}
1;
# end of program
