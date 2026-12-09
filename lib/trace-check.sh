#!/usr/bin/env bash
# The trace check: reports every broken Trace between the requirements in
# docs/requirements/ and the repo's tests, by reading references only. It never
# runs a test (docs/adr/0001-verification-is-derived-not-stored.md).
#   bash lib/trace-check.sh        (anywhere in the repo; it reads from the root)
# Prints one line per finding, `<file>: <req-id>: <reason>`, and exits 1 when
# there is any finding, 0 when none, 2 on an error (reason on stderr).
#
# 1. Verification → test. Every requirement that isn't retired and has a
#    `test: <path> "<name>"` Verification, whatever its status: <path>
#    (relative to the repo root) must be a tracked file, and <name> (everything
#    between the first `"` after the path and the last `"` on the line) must
#    occur in it as an exact substring; a name only in a comment counts.
#    A `test:` Verification of any other shape is `cannot parse Verification`.
# 2. implemented → test. An `implemented` requirement with `test: TBD`, a bare
#    `TBD`, no Verification, or a method other than test, inspection, analysis
#    or demonstration.
#    For 1 and 2, <file> is the area file; retired requirements are skipped.
# 3. test → requirement. Every `req-xxx-nnn` in a test file must name a live
#    requirement: `undefined` when xxx isn't a code in the README's Areas table
#    or the ID isn't in that Area's file, `retired` when it is retired there.
#    Test files are the tracked files matching lib/test-patterns.gitignore,
#    plus every tracked file a `test:` Verification names; .drift-ignore
#    doesn't widen the set. Legacy IDs are not checked. <file> is the test file.
#
# Errors: not in a git repo, no docs/requirements/README.md, or a file
# req-check can't parse (its reason on stderr).
# Area files are docs/requirements/*.md other than README.md, read from the
# working tree, tracked or not (so /conform can check an unstaged draft), with
# lib/req-check.sh's requirement-heading rules. "Tracked" means listed by
# `git ls-files`; a tracked file's content is read from the working tree.
# Retired means a `### ~~req-…~~` heading or `Status: retired`.
# Runtime: bash, git, coreutils and perl, as for the drift check.

set -u
lib="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fail() { echo "trace-check: $*" >&2; exit 2; }

root="$(git rev-parse --show-toplevel 2>/dev/null)" && [ -n "$root" ] || fail "not in a git repository"
cd "$root" || fail "can't enter the repo root ($root)"
[ -f docs/requirements/README.md ] || fail "no docs/requirements/README.md"

scratch="$(mktemp -d)" || fail "can't make a scratch directory"
trap 'rm -rf "$scratch"' EXIT
git ls-files -z > "$scratch/tracked" || fail "git ls-files failed"

# The tracked files matching the shared test-file patterns, by git's own
# gitignore matcher in an empty scratch repo (as the drift check does), so the
# checked repo's .gitignore files and exclude settings play no part.
patterns="$(cat -- "$lib/test-patterns.gitignore" 2>/dev/null)" && [ -n "$patterns" ] ||
  fail "can't read the test-file patterns ($lib/test-patterns.gitignore)"
git init -q --template= "$scratch/match" || fail "can't make a scratch repo"
mkdir -p "$scratch/match/.git/info" &&
  printf '%s\n' "${patterns//$'\r'/}" > "$scratch/match/.git/info/exclude" || fail "can't write the test-file patterns"
status=0
git -C "$scratch/match" -c core.excludesFile= -c core.ignoreCase=false \
  check-ignore --no-index --stdin -z < "$scratch/tracked" > "$scratch/tests" || status=$?
[ "$status" -le 1 ] || fail "can't match the test-file patterns"   # 1 just means nothing matched

perl -e '
  use strict; use warnings;
  my ($bash, $req_check, $tracked_list, $tests_list) = @ARGV;
  sub fail { print STDERR "trace-check: @_\n"; exit 2 }
  sub slurp { my $f = shift; open(my $fh, "<:raw", $f) or return undef; local $/; my $s = <$fh>; close $fh; $s // "" }
  sub nul_list { my $f = shift; grep { length } split /\0/, (slurp($f) // fail("$f: $!")) }
  my %tracked = map { $_ => 1 } nul_list($tracked_list);

  # The Areas table: area code => its area file.
  my $readme = "docs/requirements/README.md";
  my (%area_file, $in_areas);
  open(my $fh, "<", $readme) or fail("$readme: $!");
  while (my $line = <$fh>) {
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
  close $fh;

  my @area_files = grep { $_ ne $readme && -f $_ } sort glob("docs/requirements/*.md");
  my %is_area = map { $_ => 1 } @area_files;
  my %seen;
  my @table_files = grep { !$is_area{$_} && -f $_ && !$seen{$_}++ } sort values %area_file;

  # Every requirement in the area files and the files the table names, from
  # req-check --attributes.
  my @reqs;
  if (@area_files || @table_files) {
    open(my $rc, "-|", $bash, $req_check, "--attributes", @area_files, @table_files) or fail("can not run req-check: $!");
    my @fields = do { local $/ = "\0"; map { chomp; $_ } <$rc> };
    close($rc) or exit 2;   # req-check has said why on stderr
    @fields % 5 == 0 or fail("unexpected output from req-check");
    while (my ($file, $id, $heading, $status, $ver) = splice(@fields, 0, 5)) {
      push @reqs, { file => $file, id => $id, ver => $ver,
        retired => ($heading eq "retired" || $status eq "retired"), implemented => $status eq "implemented" };
    }
  }

  # Each file s requirements: id => live or retired (live if any copy is).
  my %defined;
  for my $r (@reqs) {
    my $d = \$defined{$r->{file}}{$r->{id}};
    $$d = $r->{retired} ? "retired" : "live" unless ($$d // "") eq "live";
  }

  my (@findings, @named);
  for my $r (grep { $is_area{$_->{file}} && !$_->{retired} } @reqs) {
    my ($v, $impl, $reason) = ($r->{ver}, $r->{implemented});
    if ($v eq "") { $reason = "implemented with no Verification" if $impl }
    elsif ($v eq "TBD") { $reason = "implemented with Verification: TBD" if $impl }
    elsif ($v =~ /^test:\s*TBD$/) { $reason = "implemented with test: TBD" if $impl }
    elsif ($v =~ /^test:(.*)$/) {
      if ($1 =~ /^\s*([^"]*?)\s*"(.+)"\s*$/ && length $1) {
        my ($path, $name) = ($1, $2);
        push @named, $path;
        my $content = $tracked{$path} && -f $path ? slurp($path) : undef;
        if (!defined $content) { $reason = "$path is not a tracked file" }
        elsif (index($content, $name) < 0) { $reason = "no test \"$name\" in $path" }
      } else { $reason = "cannot parse Verification" }
    }
    elsif ($v !~ /^(?:inspection|analysis|demonstration):\s*\S/) { $reason = "cannot parse Verification" if $impl }
    push @findings, "$r->{file}: $r->{id}: $reason" if defined $reason;
  }

  # Direction 3: each Requirement ID in a test file, once per file.
  %seen = ();
  for my $test (sort grep { $tracked{$_} && -f $_ && !$seen{$_}++ } nul_list($tests_list), @named) {
    my $content = slurp($test) // fail("$test: $!");
    my %cited;
    while ($content =~ /(?<![A-Za-z0-9])(req-([a-z]{3})-[0-9]+)(?![0-9])/g) {
      my ($id, $code) = ($1, $2);
      next if $cited{$id}++;
      my $state = defined $area_file{$code} ? $defined{$area_file{$code}}{$id} : undef;
      if (!defined $state) { push @findings, "$test: $id: undefined" }
      elsif ($state eq "retired") { push @findings, "$test: $id: retired" }
    }
  }

  print "$_\n" for @findings;
  exit(@findings ? 1 : 0);
' -- "$BASH" "$lib/req-check.sh" "$scratch/tracked" "$scratch/tests"
code=$?
# Any other exit (perl dying, or missing) is an error, never "no findings".
case "$code" in 0|1) exit "$code" ;; *) exit 2 ;; esac
