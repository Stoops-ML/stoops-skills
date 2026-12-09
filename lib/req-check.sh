#!/usr/bin/env bash
# The requirements check, shared by hooks/drift-check.sh and /conform's Check.
# Reports every requirement whose Statement (the text between its `### req-…`
# heading and its first attribute line) has more than one whole-word,
# case-insensitive "shall":
#   bash lib/req-check.sh <area-file>...
# Prints one line per finding, `<file>: <req-id>: <n> "shall"s`, and exits 1
# when there is any finding, 0 when none, 2 on an error (no file given, a file
# it can't read, a `### req-` heading it can't parse). Retired requirements
# (`### ~~req-…`) have no Statement to check.
# Runtime: bash and perl, as for the drift check.

set -u
[ "$#" -gt 0 ] || { echo "usage: req-check.sh <area-file>..." >&2; exit 2; }

perl -e '
  use strict; use warnings;
  my $found = 0;
  for my $file (@ARGV) {
    -f $file or do { print STDERR "req-check: $file: not a readable file\n"; exit 2 };
    open(my $fh, "<", $file) or do { print STDERR "req-check: $file: $!\n"; exit 2 };
    my ($id, $count);
    my $report = sub {
      if (defined $id && $count > 1) { print "$file: $id: $count \"shall\"s\n"; $found = 1 }
      undef $id;
    };
    while (my $line = <$fh>) {
      $line =~ s/\r?\n\z//;
      if ($line =~ /^###\s/) {
        $report->();
        next if $line =~ /^### ~~req-/;
        if ($line =~ /^### req-/) {
          ($id) = $line =~ /^### (req-[a-z]+-[0-9]+):/
            or do { print STDERR "req-check: $file:$.: cannot parse heading: $line\n"; exit 2 };
          $count = 0;
        }
      } elsif ($line =~ /^#/ || $line =~ /^- [A-Z][A-Za-z ]*:/) {
        $report->();
      } elsif (defined $id) {
        $count++ while $line =~ /\bshall\b/gi;
      }
    }
    $report->();
    close($fh);
  }
  exit($found ? 1 : 0);
' "$@"
code=$?
# Any other exit (perl dying, or missing) is an error, never "no findings".
case "$code" in 0|1) exit "$code" ;; *) exit 2 ;; esac
