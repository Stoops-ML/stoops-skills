# The Components of a repo and every Area table in it, read from git's index or
# trees. hooks/drift-check.sh puts lib/req-reader.pl and this text ahead of the
# program it gives perl -e, so it must end with the "# end of program" line,
# which also shows the hook the file isn't cut short. Perl code can load it with
# require, after lib/req-reader.pl.
#
# A conformed Component is a subfolder with a docs/requirements/README.md. Only
# files git lists are looked at, so ignored folders, nested repos and worktrees
# hold none, and installed dependencies are left out by name. The repo root is
# not a Component; it is the folder "", and each Component is its path from the
# root with a trailing "/". A file belongs to the longest of those folders its
# path starts with.
#
# Components::read($root, $scratch, @trees): for each tree (a tree-ish, or ""
# for the index) of the repo at $root, a hash
#   dirs    the Component folders, "" first
#   areas   the rows of every README's Area table, as ReqReader::areas gives
#           them, each with "dir", the folder of its README
#   errors  [README path, reason] for each Component README that can't be read
#           or parsed. The root's is read as it always was, with no errors.
# One git process lists each tree and one reads every README, however many
# Components there are. $scratch is a file it may write. Dies when git fails.
package Components {
  use strict;
  use warnings;

  my $README = "docs/requirements/README.md";

  sub output {
    my @command = @_;
    open(my $fh, "-|", @command) or die "can not run git: $!\n";
    binmode $fh;
    local $/;
    my $out = <$fh> // "";
    close($fh) or die "git failed\n";
    return $out;
  }

  # Whether the repo path $path is a tracker or docs file by where it is: under a
  # .scratch/ at any depth, or under the docs/ of one of the folders @dirs, the
  # root ("") and the conformed Components.
  sub exempt_folder {
    my ($path, @dirs) = @_;
    return 1 if "/$path" =~ m{/\.scratch/};
    return scalar grep { index($path, "${_}docs/") == 0 } @dirs;
  }

  # The READMEs of a tree: folder => blob ID. The tree ":worktree", which is no
  # tree-ish, is the working tree, untracked files that aren't ignored included;
  # its READMEs have no blob ID (undef).
  sub readmes {
    my ($root, $tree) = @_;
    my @git = ("git", "-C", $root);
    my $working = $tree eq ":worktree";
    my @list = $working
      ? (@git, "ls-files", "-z", "--cached", "--others", "--exclude-standard", "--", ":(top,glob)**/$README")
      : $tree eq ""
      ? (@git, "ls-files", "-s", "-z", "--", ":(top,glob)**/$README")
      : (@git, "ls-tree", "-r", "-z", "--full-tree", $tree);
    my %oid;
    for (split /\0/, output(@list)) {
      if ($working) {
        next unless m{\A((?:.*/)?)\Q$README\E\z}s && -f "$root/$_";
        my $dir = $1;
        $oid{$dir} = undef unless "/$dir" =~ m{/(?:node_modules|bower_components)/};
        next;
      }
      next unless m{\A[0-9]+ (?:blob )?([0-9a-f]+)(?: [0-9])?\t((?:.*/)?)\Q$README\E\z}s;
      my ($oid, $dir) = ($1, $2);
      next if "/$dir" =~ m{/(?:node_modules|bower_components)/};
      $oid{$dir} = $oid;
    }
    return \%oid;
  }

  # The contents of the blobs, by ID; an ID that can't be read has none.
  sub contents {
    my ($root, $scratch, @oids) = @_;
    my %content;
    return \%content unless @oids;
    open(my $list, ">:raw", $scratch) or die "$scratch: $!\n";
    print $list map { "$_\n" } @oids;
    close($list) or die "$scratch: $!\n";
    open(STDIN, "<", $scratch) or die "$scratch: $!\n";
    open(my $fh, "-|", "git", "-C", $root, "cat-file", "--batch") or die "can not run git: $!\n";
    binmode $fh;
    for my $oid (@oids) {
      my $header = <$fh> // die "git cat-file failed\n";
      my ($size) = $header =~ /\A[0-9a-f]+ blob ([0-9]+)\n\z/ or next;
      my $content = "";
      if ($size) { (read($fh, $content, $size) // -1) == $size or die "git cat-file failed\n" }
      (read($fh, my $newline, 1) // 0) == 1 or die "git cat-file failed\n";
      $content{$oid} = $content;
    }
    close($fh) or die "git cat-file failed\n";
    return \%content;
  }

  sub read {
    my ($root, $scratch, @trees) = @_;
    my @readmes = map { readmes($root, $_) } @trees;
    my %oids = map { $_ => 1 } map { values %$_ } @readmes;
    my $content = contents($root, $scratch, sort keys %oids);
    my @read;
    for my $readme (@readmes) {
      my (@areas, @errors);
      my @dirs = sort grep { $_ ne "" } keys %$readme;
      for my $dir ("", @dirs) {
        next unless defined $readme->{$dir};
        my $text = $content->{ $readme->{$dir} };
        my $error = defined $text ? ($dir eq "" ? undef : ReqReader::table_error($text)) : "can't be read";
        die "git cat-file failed\n" if $dir eq "" && !defined $text;
        if (defined $error) { push @errors, ["$dir$README", $error]; next }
        push @areas, map { +{ %$_, dir => $dir } } ReqReader::areas($text, $dir);
      }
      push @read, { dirs => ["", @dirs], areas => \@areas, errors => \@errors };
    }
    return @read;
  }

  # For each Area code that two tables of @areas use, [code, their READMEs].
  sub duplicates {
    my %readmes;
    $readmes{ $_->{code} }{"$_->{dir}$README"} = 1 for @_;
    return map { [$_, sort keys %{ $readmes{$_} }] }
      grep { keys %{ $readmes{$_} } > 1 } sort keys %readmes;
  }
}
1;
# end of program
