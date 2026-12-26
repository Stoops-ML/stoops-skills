#!/usr/bin/env bash
# The trace check: reports every broken Trace between the requirements in
# docs/requirements/ and the repo's tests, by reading references only. It never
# runs a test (docs/adr/0001-verification-is-derived-not-stored.md).
#   bash lib/trace-check.sh                     (the working tree; /conform)
#   bash lib/trace-check.sh <tree> [<base>...]  (git trees; the drift check)
# Run anywhere in the repo; it reads from the root.
# Prints one line per finding, `<file>: <req-id>: <reason>`, and exits 1 when
# there is any finding, 0 when none, 2 on an error (reason on stderr).
#
# 1. Verification → test. Every requirement that isn't retired and has a
#    `test: <path> "<name>"[; <path> "<name>"]…` Verification, whatever its
#    status, for each entry on its own (one finding per broken entry, in entry
#    order): <path> (relative to the repo root) must be a tracked file present
#    in the working tree, and <name> must occur in it as an exact substring; a
#    name only in a comment counts. A name runs from the first `"` after the
#    path to the first `"` followed by optional whitespace and then `;` or the
#    end of the line, so it may hold `"` but not `";`. A path holds no `"` and
#    no `;`.
#    A `test:` Verification of any other shape (an empty entry, a trailing
#    `;`, an entry with no path or no quoted name, text after a name, TBD as
#    one entry of a list) is `cannot parse Verification`.
# 2. implemented → test. An `implemented` requirement with `test: TBD`, a bare
#    `TBD`, no Verification, or a method other than test, inspection, analysis
#    or demonstration.
#    For 1 and 2, <file> is the area file; retired requirements are skipped.
# 3. test → requirement. Every `req-xxx-nnn` in a test file must name a live
#    requirement: `undefined` when xxx isn't a code in the README's Areas table
#    or the ID isn't in that Area's file, `retired` when it is retired there.
#    Test files are the tracked files matching lib/test-patterns.gitignore and
#    not matched by docs/requirements/.drift-ignore (gitignore syntax; so a
#    fixture can hold a made-up ID), plus every tracked file any `test:`
#    Verification entry names (a retired requirement's too), .drift-ignore or
#    not; .drift-ignore doesn't widen the set. Legacy IDs are not checked.
#    <file> is the test file.
# 4. source → requirement. Every `req-xxx-nnn` in a source file (a Citation)
#    must name a live requirement, with direction 3's findings and ID matching.
#    Source files are the tracked files that aren't test files (direction 3's
#    set), aren't under docs/ or .scratch/ (spec and ticket text), aren't
#    Markdown (*.md: a Citation is a code comment, and prose such as the
#    installed CLAUDE.md section quotes example IDs), aren't matched by
#    .drift-ignore, and aren't binary (a NUL byte). Legacy IDs are not checked,
#    and an `implemented` requirement nobody cites is not a finding. <file> is
#    the source file.
# 5. new test → Requirement ID in its name. Only with <base> trees. A `test:`
#    entry of a live requirement is a finding when no base has that entry on
#    that requirement, its <name> occurs (exact substring) in no test file at
#    any base, and <name> holds no live Requirement ID, `req-xxx-nnn` or
#    `req_xxx_nnn`, ignoring case; the ID needn't be the listing requirement's.
#    Test files at a base are direction 3's set, counting the files that the
#    base's Verifications or <tree>'s name, so a moved, split or renamed test
#    file, and an existing test newly listed, pass. Exempt when every base is
#    readable and none has the requirements README: the commit installs the
#    workflow. An unreadable base has no entry and no test. <file> is the area
#    file.
#
# Errors: not in a git repo, no docs/requirements/README.md, or a file
# req-check can't parse (its reason on stderr).
# Area files are what lib/paths.sh's is_area_file says, with lib/req-check.sh's
# requirement-heading rules. Retired means a `### ~~req-…~~` heading or
# `Status: retired`.
#
# Working tree (no arguments): area files are read from the working tree,
# tracked or not (so /conform can check an unstaged draft). "Tracked" means
# listed by `git ls-files`; a tracked file's content is read from the working
# tree, as is .drift-ignore.
#
# Git trees: <tree> (any tree-ish) is read in place of the working tree, from
# git's objects, with no checkout: "tracked" means in the tree, and content is
# the blob's, so line endings and .gitattributes play no part. .drift-ignore is
# read from HEAD, so the tree being checked can't exempt its own files. The one
# exception: while HEAD has no requirements README (or there is no commit), the
# tree installs the workflow, and its own .drift-ignore is read.
# With <base> trees, only the findings that no base has are printed (a base the
# check can't read counts as having none), and nothing is checked (exit 0)
# unless a file differing between <tree> and the first base can change a trace:
# an area file, the requirements README, a test file, or a file a
# `- Verification:` line in <tree> names (renames count as a delete and an add).
# Runtime: bash, git, coreutils and perl, as for the drift check.

set -u
# This directory, as an absolute path, with no program start.
lib="${BASH_SOURCE[0]%/*}"
[ "$lib" != "${BASH_SOURCE[0]}" ] || lib=.
case "$lib" in /* | [A-Za-z]:*) ;; *) lib="$PWD/$lib" ;; esac
fail() { echo "trace-check: $*" >&2; exit 2; }
. "$lib/paths.sh" || fail "can't read the path rules ($lib/paths.sh)"

root="$(git rev-parse --show-toplevel 2>/dev/null)" && [ -n "$root" ] || fail "not in a git repository"
cd "$root" || fail "can't enter the repo root ($root)"

# One rev-parse for them all; one each only when some argument isn't a tree.
trees=()
if [ "$#" -gt 0 ]; then
  if resolved="$(git rev-parse "${@/%/^\{tree\}}" 2>/dev/null)"; then
    mapfile -t trees <<< "$resolved"
  else
    for arg in "$@"; do
      if tree="$(git rev-parse -q --verify "$arg^{tree}" 2>/dev/null)"; then
        trees+=("$tree")
      elif [ "${#trees[@]}" -eq 0 ]; then
        fail "not a tree: $arg"
      fi
    done
  fi
fi
if [ "$#" -eq 0 ]; then
  [ -f docs/requirements/README.md ] || fail "no docs/requirements/README.md"
fi

patterns="$(read_test_patterns)" || fail "can't read the test-file patterns ($lib/test-patterns.gitignore)"
scratch="$(mktemp -d)" || fail "can't make a scratch directory"
trap 'rm -rf "$scratch"' EXIT
new_matcher "$scratch/match" || fail "can't make a scratch repo"

# Whether a file that differs between the first base and the tree can change a
# trace. The Verification lines are searched for each path as plain text: a
# chance match only costs a full check.
stages_trace_input() {
  local path lines status=0 changed=()
  git diff-tree -r -z --name-only --no-renames "${trees[1]}" "${trees[0]}" > "$scratch/changed" ||
    fail "git diff-tree failed"
  while IFS= read -r -d '' path; do
    [ "$path" != docs/requirements/README.md ] && ! is_area_file "$path" || return 0
    changed+=("$path")
  done < "$scratch/changed"
  [ "${#changed[@]}" -gt 0 ] || return 1
  matching_paths "$scratch/match" "$patterns" < "$scratch/changed" > "$scratch/changed-tests" ||
    fail "can't match the test-file patterns"
  [ ! -s "$scratch/changed-tests" ] || return 0
  lines="$(git grep -h -a -E --no-textconv --no-color --no-recurse-submodules -e '^- Verification:' \
    "${trees[0]}" -- ':(glob)docs/requirements/*.md')" || status=$?
  [ "$status" -le 1 ] || fail "git grep failed"
  for path in "${changed[@]}"; do
    [[ "$lines" != *"$path"* ]] || return 0
  done
  return 1
}
if [ "${#trees[@]}" -gt 1 ]; then stages_trace_input || exit 0; fi

# The candidates to read, and every area file, in the working tree or in
# any of the trees. In a tree only a file holding "req-" can cite a
# requirement, so git grep picks those out and the patterns below are matched
# against them alone: matching every path of a large repo takes seconds.
if [ "${#trees[@]}" -eq 0 ]; then
  git ls-files -z > "$scratch/candidates" || fail "git ls-files failed"
  shopt -s nullglob dotglob
  for path in docs/requirements/*.md; do
    if is_area_file "$path" && [ -f "$path" ]; then printf '%s\0' "$path"; fi
  done > "$scratch/areas"
  shopt -u nullglob dotglob
else
  : > "$scratch/candidates"
  : > "$scratch/requirements"
  status=0
  git grep -l -z -F --full-name --no-textconv --no-color --no-recurse-submodules \
    -e req- "${trees[0]}" > "$scratch/grep" || status=$?
  [ "$status" -le 1 ] || fail "git grep failed"
  while IFS= read -r -d '' path; do
    printf '%s\0' "${path#"${trees[0]}:"}"
  done < "$scratch/grep" > "$scratch/candidates"
  # A base can cite only in those files or in one that differs from the tree.
  for tree in "${trees[@]}"; do
    git diff-tree -r -z --name-only --no-renames "${trees[0]}" "$tree" >> "$scratch/candidates" &&
      git ls-tree -z --name-only --full-tree "$tree" -- docs/requirements/ >> "$scratch/requirements" ||
      fail "can't list the files in $tree"
  done
  while IFS= read -r -d '' path; do
    if is_area_file "$path"; then printf '%s\0' "$path"; fi
  done < "$scratch/requirements" > "$scratch/areas"
fi

# The paths matching the shared test-file patterns, and those matching the
# repo's own .drift-ignore (CRLF line endings are read as LF).
matching_paths "$scratch/match" "$patterns" < "$scratch/candidates" > "$scratch/tests" ||
  fail "can't match the test-file patterns"
drift_ignore=""
ignore_file=docs/requirements/.drift-ignore
if [ "${#trees[@]}" -eq 0 ]; then
  if [ -f "$ignore_file" ]; then
    drift_ignore="$(cat -- "$ignore_file")" || fail "can't read $ignore_file"
  fi
else
  # HEAD's, unless HEAD has no requirements README: then the tree installs the
  # workflow, and there is nothing older to hold it to.
  ignore_rev=HEAD
  if readme="$(git ls-tree --name-only --full-tree HEAD -- docs/requirements/README.md 2>/dev/null)"; then
    [ -n "$readme" ] || ignore_rev="${trees[0]}"
  elif git rev-parse -q --verify HEAD >/dev/null; then
    fail "can't read HEAD"
  else
    ignore_rev="${trees[0]}"   # no commit yet
  fi
  if git rev-parse -q --verify "$ignore_rev:$ignore_file" >/dev/null 2>&1; then
    drift_ignore="$(git cat-file blob "$ignore_rev:$ignore_file")" || fail "can't read $ignore_file"
  fi
fi
drift_ignore="${drift_ignore//$'\r'/}"
matching_paths "$scratch/match" "$drift_ignore" < "$scratch/candidates" > "$scratch/ignored" ||
  fail "can't match the .drift-ignore patterns"
# For direction 5, which matches files at a base that aren't candidates.
printf '%s\n' "$patterns" > "$scratch/patterns" && printf '%s\n' "$drift_ignore" > "$scratch/drift-ignore" ||
  fail "can't write the patterns"
bases_given=$(($# > 1 ? $# - 1 : 0))

perl -e '
  use strict; use warnings;
  my ($bash, $req_check, $paths_sh, $scratch, $bases_given, @trees) = @ARGV;
  sub fail { die "@_\n" }
  sub slurp { my $f = shift; open(my $fh, "<:raw", $f) or return undef; local $/; my $s = <$fh>; close $fh; $s // "" }
  sub nul_list { my $f = shift; grep { length } split /\0/, (slurp($f) // fail("$f: $!")) }
  my %is_test_path = map { $_ => 1 } nul_list("$scratch/tests");
  my %is_ignored = map { $_ => 1 } nul_list("$scratch/ignored");
  my %is_area = map { $_ => 1 } nul_list("$scratch/areas");
  my $readme = "docs/requirements/README.md";

  # What a check reads: "tracked", the tracked paths; "has", whether a path has
  # content; "read", that content; "load", fetches contents ahead of "read";
  # "cites", whether a file may hold a Requirement ID; "req_check", the path to
  # give req-check for a file.
  sub working_tree {
    my %tracked = map { $_ => 1 } nul_list("$scratch/candidates");
    return {
      tracked => \%tracked,
      has => sub { -f $_[0] },
      read => sub { slurp($_[0]) // fail("$_[0]: $!") },
      load => sub {},
      cites => sub { 1 },
      req_check => sub { $_[0] },
    };
  }

  sub git_output {
    my @args = @_;
    open(my $fh, "-|", "git", @args) or fail("can not run git: $!");
    binmode $fh;
    local $/;
    my $out = <$fh> // "";
    close($fh) or fail("git $args[0] failed");
    return $out;
  }

  # Blob contents by object ID, read by one git cat-file for each load.
  my %blob;
  sub load_blobs {
    my %want = map { $_ => 1 } grep { !exists $blob{$_} } @_;
    return unless %want;
    open(my $list, ">:raw", "$scratch/oids") or fail("$scratch/oids: $!");
    print $list map { "$_\n" } keys %want;
    close($list) or fail("$scratch/oids: $!");
    open(STDIN, "<", "$scratch/oids") or fail("$scratch/oids: $!");
    open(my $fh, "-|", "git", "cat-file", "--batch") or fail("can not run git: $!");
    binmode $fh;
    for (keys %want) {
      my ($oid, $size) = (<$fh> // "") =~ /\A([0-9a-f]+) blob ([0-9]+)\n\z/ or fail("git cat-file failed");
      my $content = "";
      if ($size) { (read($fh, $content, $size) // -1) == $size or fail("git cat-file failed") }
      (read($fh, my $newline, 1) // 0) == 1 or fail("git cat-file failed");
      $blob{$oid} = $content;
    }
    close($fh) or fail("git cat-file failed");
  }

  my $copies = 0;
  sub git_tree {
    my $tree = shift;
    my (%tracked, %oid);
    for (split /\0/, git_output("ls-tree", "-r", "-z", "--full-tree", $tree)) {
      my ($type, $oid, $path) = /\A[0-9]+ ([a-z]+) ([0-9a-f]+)\t(.*)\z/s or fail("unexpected output from git ls-tree");
      $tracked{$path} = 1;
      $oid{$path} = $oid if $type eq "blob";
    }
    my %cites = map { $_ => 1 } nul_list("$scratch/candidates");
    my $load = sub { load_blobs(map { $oid{$_} // () } @_) };
    my $read = sub { $load->($_[0]); $blob{ $oid{ $_[0] } } };
    return {
      tree => $tree,
      tracked => \%tracked,
      has => sub { exists $oid{ $_[0] } },
      read => $read,
      load => $load,
      cites => sub { $cites{ $_[0] } },
      # A copy under a number, so that no two paths share a file on any OS.
      req_check => sub {
        my $copy = "$scratch/copy-" . ++$copies;
        open(my $fh, ">:raw", $copy) or fail("$copy: $!");
        print $fh $read->($_[0]);
        close($fh) or fail("$copy: $!");
        return $copy;
      },
    };
  }

  # Runs req-check --attributes on the files at the repo paths given and
  # returns its fields, naming the files by those paths.
  sub attributes {
    my ($view, @paths) = @_;
    $view->{load}->(@paths);
    my %path_of = map { $view->{req_check}->($_) => $_ } @paths;
    my %copy_of = reverse %path_of;
    open(my $rc, "-|", $bash, "-c", q{err=$1; shift; exec "$BASH" "$@" 2>"$err"}, "req-check",
      "$scratch/req-check.err", $req_check, "--attributes", map { $copy_of{$_} } @paths) or fail("can not run req-check: $!");
    binmode $rc;
    my @fields = do { local $/ = "\0"; map { chomp; $_ } <$rc> };
    unless (close($rc)) {
      my $why = slurp("$scratch/req-check.err") // "";
      $why =~ s/\Q$_\E:/$path_of{$_}:/g for keys %path_of;
      $why =~ s/\n\z//;
      fail($why);
    }
    @fields % 5 == 0 or fail("unexpected output from req-check");
    $fields[$_] = $path_of{ $fields[$_] } for grep { $_ % 5 == 0 } 0 .. $#fields;
    return @fields;
  }

  # The kind of a Verification value, plus its [path, name] entries for kind
  # "test", read as direction 1 in the header says.
  sub verification {
    my $v = shift;
    return "none" if $v eq "";
    return "tbd" if $v eq "TBD";
    return "test-tbd" if $v =~ /^test:\s*TBD$/;
    if ($v =~ /^test:(.*)$/) {
      my ($rest, @entries) = ($1);
      while (1) {
        $rest =~ /\G\s*([^";]*?)\s*"(.+?)"\s*(;|\z)/gc && length $1 or return "bad-test";
        push @entries, [$1, $2];
        return ("test", @entries) if $3 eq "";
      }
    }
    return "other" if $v =~ /^(?:inspection|analysis|demonstration):\s*\S/;
    return "bad";
  }
  my %implemented_reason = (none => "implemented with no Verification", tbd => "implemented with Verification: TBD",
    "test-tbd" => "implemented with test: TBD", bad => "cannot parse Verification");

  # A test: entry on a requirement, as one hash key.
  sub entry_key { my ($r, $path, $name) = @_; join "\0", $r->{id}, $path, $name }

  # The requirements in what $view reads: "area_file" and "defined", to look
  # up an ID; "parsed", each live requirement with its Verification; "listed",
  # every test: entry of any requirement; "paths", the files those name.
  sub requirements {
    my $view = shift;
    my %tracked = %{ $view->{tracked} };
    my $has = $view->{has};
    $view->{load}->($readme);
    $has->($readme) or fail("no $readme");

    # The Areas table: area code => its area file.
    my (%area_file, $in_areas);
    for my $line (split /^/, $view->{read}->($readme)) {
      $line =~ s/\r?\n\z//;
      if ($line =~ /^##\s/) { $in_areas = $line =~ /^##\s+Areas\s*$/; next }
      next unless $in_areas && $line =~ s/^\s*\|//;
      $line =~ s/\|\s*$//;
      my @cells = map { s/\A\s+|\s+\z//gr } split /(?<!\\)\|/, $line, -1;
      next unless @cells >= 3 && $cells[0] =~ /^[a-z]{3}$/;
      my $file = $cells[2] =~ /^\[[^\]]*\]\(([^)\s]+)\)$/ ? $1 : $cells[2];
      $file =~ s{^\./}{};
      $area_file{$cells[0]} = "docs/requirements/$file";
    }

    my @area_files = grep { $has->($_) } sort keys %is_area;
    my %seen;
    # A table file outside the area files counts only when tracked under
    # exactly that name (not just -f, which matches any case on Windows).
    my @table_files = grep { !$is_area{$_} && $tracked{$_} && $has->($_) && !$seen{$_}++ } sort values %area_file;

    # Every requirement in the area files and the files the table names, from
    # req-check --attributes.
    my @reqs;
    if (@area_files || @table_files) {
      my @fields = attributes($view, @area_files, @table_files);
      while (my ($file, $id, $heading, $status, $ver) = splice(@fields, 0, 5)) {
        push @reqs, { file => $file, id => $id, ver => $ver,
          retired => ($heading eq "retired" || $status eq "retired"), implemented => $status eq "implemented" };
      }
    }

    # Per file, each requirement ID => "live" or "retired" (live if any copy is).
    my %defined;
    for my $r (@reqs) {
      my $state = \$defined{$r->{file}}{$r->{id}};
      $$state = $r->{retired} ? "retired" : "live" unless ($$state // "") eq "live";
    }

    my (@verification_paths, @parsed, %listed);
    for my $r (grep { $is_area{$_->{file}} } @reqs) {
      my ($kind, @entries) = verification($r->{ver});
      push @verification_paths, map { $_->[0] } @entries;
      $listed{ entry_key($r, @$_) } = 1 for @entries;
      push @parsed, [$r, $kind, @entries] unless $r->{retired};
    }
    return { area_file => \%area_file, defined => \%defined, parsed => \@parsed,
      listed => \%listed, paths => \@verification_paths };
  }

  # Whether the Requirement ID req-<code>-<number> is live, dead or unknown.
  sub state_of {
    my ($at, $id, $code) = @_;
    my $file = $at->{area_file}{$code};
    return defined $file ? $at->{defined}{$file}{$id} : undef;
  }

  # Directions 1 to 4: every finding in what $view reads, whose requirements
  # are $at.
  sub findings {
    my ($view, $at) = @_;
    my %tracked = %{ $view->{tracked} };
    my $has = $view->{has};
    my @verification_paths = @{ $at->{paths} };
    my (@findings, %seen);

    # The files directions 3 and 4 read.
    my @tests = sort grep { $tracked{$_} && $has->($_) && !$seen{$_}++ }
      (grep { $is_test_path{$_} && !$is_ignored{$_} } keys %tracked), @verification_paths;
    my %is_test = map { $_ => 1 } @tests;
    my @sources = sort grep { !$is_test{$_} && !$is_ignored{$_} && !m{^(?:docs|\.scratch)/|\.md\z} && $has->($_) } keys %tracked;
    @tests = grep { $view->{cites}->($_) } @tests;
    @sources = grep { $view->{cites}->($_) } @sources;
    $view->{load}->(grep { $tracked{$_} } @verification_paths, @tests, @sources);

    for (@{ $at->{parsed} }) {
      my ($r, $kind, @entries) = @$_;
      my @reasons;
      for my $entry (@entries) {
        my ($path, $name) = @$entry;
        if (!$tracked{$path}) { push @reasons, "$path is not a tracked file" }
        elsif (!$has->($path)) { push @reasons, "$path is missing from the working tree" }
        elsif (index($view->{read}->($path), $name) < 0) { push @reasons, "no test \"$name\" in $path" }
      }
      if ($kind eq "bad-test") { push @reasons, "cannot parse Verification" }
      elsif ($r->{implemented} && $implemented_reason{$kind}) { push @reasons, $implemented_reason{$kind} }
      push @findings, "$r->{file}: $r->{id}: $_" for @reasons;
    }

    # Each ID cited in a file, once per file; a finding when it is not live.
    my $check_citations = sub {
      my ($file, $content) = @_;
      my %cited;
      while ($content =~ /(?<![A-Za-z0-9])(req-([a-z]{3})-[0-9]+)(?![0-9])/g) {
        my ($id, $code) = ($1, $2);
        next if $cited{$id}++;
        my $state = state_of($at, $id, $code);
        if (!defined $state) { push @findings, "$file: $id: undefined" }
        elsif ($state eq "retired") { push @findings, "$file: $id: retired" }
      }
    };
    # Direction 3: each Requirement ID in a test file, once per file.
    $check_citations->($_, $view->{read}->($_)) for @tests;
    # Direction 4: each Requirement ID in a source file, once per file.
    for my $src (@sources) {
      my $content = $view->{read}->($src);
      $check_citations->($src, $content) unless $content =~ /\0/;
    }
    return @findings;
  }

  sub holds_live_id {
    my ($at, $name) = @_;
    while ($name =~ /(?<![A-Za-z0-9])req([-_])([a-z]{3})\1([0-9]+)/gi) {
      my ($code, $number) = (lc $2, $3);
      return 1 if (state_of($at, "req-$code-$number", $code) // "") eq "live";
    }
    return 0;
  }

  # The paths among those given that match the patterns in the file $patterns,
  # by matching_paths (lib/paths.sh).
  sub matching {
    my ($patterns, @paths) = @_;
    return () unless @paths;
    open(my $list, ">:raw", "$scratch/to-match") or fail("$scratch/to-match: $!");
    print $list map { "$_\0" } @paths;
    close($list) or fail("$scratch/to-match: $!");
    open(STDIN, "<", "$scratch/to-match") or fail("$scratch/to-match: $!");
    open(my $fh, "-|", $bash, "-c", q{. "$1" && patterns=$(cat "$3") && matching_paths "$2" "$patterns"}, "match",
      $paths_sh, "$scratch/match", $patterns) or fail("can not run bash: $!");
    binmode $fh;
    local $/;
    my $out = <$fh> // "";
    close($fh) or fail("can not match the patterns in $patterns");
    return grep { length } split /\0/, $out;
  }

  # The names among those given that a test file in $view holds. $named: the
  # files a Verification names, test files whatever the patterns say. One git
  # grep and one match for them all: a new Area can list dozens of old tests.
  sub names_in_test_files {
    my ($view, $named, @names) = @_;
    return () unless @names;
    my $tree = $view->{tree};
    # From a file, so that no byte of a name passes through a command line.
    open(my $patterns, ">:raw", "$scratch/names") or fail("$scratch/names: $!");
    print $patterns map { "$_\n" } @names;
    close($patterns) or fail("$scratch/names: $!");
    open(my $fh, "-|", "git", "grep", "-l", "-z", "-F", "--full-name", "--no-textconv", "--no-color",
      "--no-recurse-submodules", "-f", "$scratch/names", $tree) or fail("can not run git: $!");
    binmode $fh;
    my $out = do { local $/; <$fh> // "" };   # load, below, reads by line
    close($fh) or $? >> 8 == 1 or fail("git grep failed");   # 1: no match
    my @holding = map { substr($_, length("$tree:")) } grep { length } split /\0/, $out;
    my @matched = matching("$scratch/patterns", grep { !$named->{$_} } @holding);
    my %ignored = map { $_ => 1 } matching("$scratch/drift-ignore", @matched);
    my @tests = ((grep { $named->{$_} } @holding), grep { !$ignored{$_} } @matched);
    $view->{load}->(@tests);
    return grep { my $name = $_; grep { index($view->{read}->($_), $name) >= 0 } @tests } @names;
  }

  # Direction 5: the findings for the new tests in $at, the requirements of
  # the tree being checked, against the bases.
  sub nameless_findings {
    my ($at, @bases) = @_;
    my @new;
    for (@{ $at->{parsed} }) {
      my ($r, undef, @entries) = @$_;
      push @new, map { [$r, @$_] } grep { !holds_live_id($at, $_->[1]) } @entries;
    }
    return () unless @new;
    my @views = grep { defined } map { scalar eval { git_tree($_) } } @bases;
    return () if @views == $bases_given && !grep { $_->{tracked}{$readme} } @views;

    my %named = map { $_ => 1 } @{ $at->{paths} };
    for my $view (@views) {
      my $old = eval { requirements($view) } or next;
      $named{$_} = 1 for @{ $old->{paths} };
      @new = grep { !$old->{listed}{ entry_key(@$_) } } @new;
    }
    for my $view (@views) {
      my %held = map { $_ => 1 } names_in_test_files($view, \%named, map { $_->[2] } @new);
      @new = grep { !$held{ $_->[2] } } @new;
    }
    return map { my ($r, $path, $name) = @$_;
      "$r->{file}: $r->{id}: new test \"$name\" in $path has no live Requirement ID in its name" } @new;
  }

  my @findings;
  unless (eval {
    my ($tree, @bases) = @trees;
    my $view = defined $tree ? git_tree($tree) : working_tree();
    my $at = requirements($view);
    @findings = findings($view, $at);
    if (@findings) {
      for my $base (@bases) {
        my %old = map { $_ => 1 } eval { my $b = git_tree($base); findings($b, requirements($b)) };
        @findings = grep { !$old{$_} } @findings;
      }
    }
    push @findings, nameless_findings($at, @bases) if $bases_given;
    1;
  }) { print STDERR "trace-check: $@"; exit 2 }
  print "$_\n" for @findings;
  exit(@findings ? 1 : 0);
' -- "$BASH" "$lib/req-check.sh" "$lib/paths.sh" "$scratch" "$bases_given" "${trees[@]+"${trees[@]}"}"
code=$?
# Any other exit (perl dying, or missing) is an error, never "no findings".
case "$code" in 0|1) exit "$code" ;; *) exit 2 ;; esac
