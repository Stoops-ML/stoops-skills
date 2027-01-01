# The Components of a repo, every Area table and every drift ignore file in it,
# read from git's index or trees. hooks/drift-check.sh puts lib/req-reader.pl
# and this text ahead of the program it gives perl -e, so it must end with the
# "# end of program" line, which also shows the hook the file isn't cut short.
# Perl code can load it with require, after lib/req-reader.pl.
#
# A conformed Component is a subfolder with a docs/requirements/README.md. Only
# files git lists are looked at, so ignored folders, nested repos and worktrees
# hold none, and installed dependencies are left out by name. The repo root is
# not a Component; it is the folder "", and each Component is its path from the
# root with a trailing "/". A file belongs to the longest of those folders its
# path starts with.
#
# Components::read($root, $scratch, @trees): for each tree (a tree-ish, or ""
# for the index, or ":worktree" for the working tree) of the repo at $root, a
# hash
#   dirs    the Component folders, "" first
#   areas   the rows of every README's Area table, as ReqReader::areas gives
#           them, each with "dir", the folder of its README
#   errors  [README path, reason] for each Component README that can't be read
#           or parsed. The root's is read as it always was, with no errors.
#   ignores [folder, patterns] for each docs/requirements/.drift-ignore of the
#           root and the conformed Components; the patterns are relative to the
#           folder
# One git process lists each tree and one reads every README and ignore file,
# however many Components there are. $scratch is a file it may write. Dies when
# git fails, and when an ignore file or the root's README can't be read.
package Components {
  use strict;
  use warnings;

  my $README = "docs/requirements/README.md";
  my $IGNORE = "docs/requirements/.drift-ignore";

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
  # root ("") and the conformed Components. lib/paths.sh's in_record_folder is the
  # drift check's form, which leaves the root's docs/ to its default exemptions.
  sub in_record_folder {
    my ($path, @dirs) = @_;
    return 1 if "/$path" =~ m{/\.scratch/};
    return scalar grep { index($path, "${_}docs/") == 0 } @dirs;
  }

  # The READMEs and drift ignore files of a tree, each as folder => blob ID. The
  # tree ":worktree", which is no tree-ish, is the working tree, untracked files
  # that aren't ignored included; there the ID is ":worktree:<path>".
  sub requirements_files {
    my ($root, $tree) = @_;
    my @git = ("git", "-C", $root);
    my @names = (":(top,glob)**/$README", ":(top,glob)**/$IGNORE");
    my $working = $tree eq ":worktree";
    my @list = $working
      ? (@git, "ls-files", "-z", "--cached", "--others", "--exclude-standard", "--", @names)
      : $tree eq ""
      ? (@git, "ls-files", "-s", "-z", "--", @names)
      : (@git, "ls-tree", "-r", "-z", "--full-tree", $tree);
    my (%readme, %ignore);
    for (split /\0/, output(@list)) {
      my ($oid, $dir, $name);
      if ($working) {
        next unless m{\A((?:.*/)?)(\Q$README\E|\Q$IGNORE\E)\z}s && -f "$root/$_";
        ($oid, $dir, $name) = (":worktree:$_", $1, $2);
      } else {
        next unless m{\A[0-9]+ (?:blob )?([0-9a-f]+)(?: [0-9])?\t((?:.*/)?)(\Q$README\E|\Q$IGNORE\E)\z}s;
        ($oid, $dir, $name) = ($1, $2, $3);
      }
      next if "/$dir" =~ m{/(?:node_modules|bower_components)/};
      ($name eq $README ? \%readme : \%ignore)->{$dir} = $oid;
    }
    # A folder with no README isn't a Component; the root's file always counts.
    delete @ignore{ grep { $_ ne "" && !defined $readme{$_} } keys %ignore };
    return [\%readme, \%ignore];
  }

  # The contents of the blobs and working tree files, by ID; one that can't be
  # read has none.
  sub contents {
    my ($root, $scratch, @ids) = @_;
    my (%content, @oids);
    for my $id (@ids) {
      if ($id !~ /\A:worktree:(.*)\z/s) { push @oids, $id }
      elsif (open(my $fh, "<:raw", "$root/$1")) {
        local $/;
        $content{$id} = <$fh> // "";
      }
    }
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
    my @files = map { requirements_files($root, $_) } @trees;
    my %oids = map { $_ => 1 } map { values %$_ } map { @$_ } @files;
    my $content = contents($root, $scratch, sort keys %oids);
    my @read;
    for (@files) {
      my ($readme, $ignore) = @$_;
      my (@areas, @errors, @ignores);
      for my $dir (sort keys %$ignore) {
        push @ignores, [$dir, $content->{ $ignore->{$dir} } // die "git cat-file failed\n"];
      }
      my @dirs = sort grep { $_ ne "" } keys %$readme;
      for my $dir ("", @dirs) {
        next unless defined $readme->{$dir};
        my $text = $content->{ $readme->{$dir} };
        my $error = defined $text ? ($dir eq "" ? undef : ReqReader::table_error($text)) : "can't be read";
        die "git cat-file failed\n" if $dir eq "" && !defined $text;
        if (defined $error) { push @errors, ["$dir$README", $error]; next }
        push @areas, map { +{ %$_, dir => $dir } } ReqReader::areas($text, $dir);
      }
      push @read, { dirs => ["", @dirs], areas => \@areas, errors => \@errors, ignores => \@ignores };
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
