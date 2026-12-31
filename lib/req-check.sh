#!/usr/bin/env bash
# The requirements check, shared by hooks/drift-check.sh and /conform's Check:
# the command line over the requirements reader (lib/req-reader.pl).
# Reports every requirement whose Statement (the text between its `### req-…`
# heading and its first attribute line, `- Status:`) has more than one
# whole-word, case-insensitive "shall":
#   bash lib/req-check.sh <area-file>...
#   bash lib/req-check.sh --statements <area-file>...
#   bash lib/req-check.sh --attributes <area-file>...
# Prints one line per finding, `<file>: <req-id>: <n> "shall"s`, and exits 1
# when there is any finding, 0 when none. With --statements it prints, for
# every live requirement, `<file>`, `<req-id>` and its Statement (CR dropped,
# outer whitespace trimmed), each NUL-terminated, and exits 0: the drift check
# compares Statements with it, so both read the same boundaries. With
# --attributes it prints, for every requirement, live or retired, `<file>`,
# `<req-id>`, `live` or `retired` (from its heading), and the values of its
# first `- Status:` and `- Verification:` lines between its heading and the
# next heading, in any order (trimmed, CR dropped; empty when missing), each
# NUL-terminated, and exits 0. Every mode exits 2 on an error: no file given,
# a NUL byte in a file (it would end a --statements field early), a path that
# isn't a readable regular file, or a heading that names a requirement
# (any `#`s, then `req-` or `~~req-`, in any case) but isn't exactly
# `### req-xxx-nnn: <title>` or `### ~~req-xxx-nnn~~: <title>`.
# Retired requirements (`### ~~req-…~~`) have no Statement to check.
# A later file's error still exits 2 after earlier files' findings are printed.
# Runtime: bash and perl, as for the drift check.

set -u
mode=findings
case "${1:-}" in
  --statements) mode=statements; shift ;;
  --attributes) mode=attributes; shift ;;
esac
[ "$#" -gt 0 ] || { echo "usage: req-check.sh [--statements | --attributes] <area-file>..." >&2; exit 2; }

# This directory, as an absolute path (perl's require searches no relative one),
# with no program start. A Windows path may use backslashes throughout.
self="${BASH_SOURCE[0]//\\//}"
lib="${self%/*}"
[ "$lib" != "$self" ] || lib=.
case "$lib" in /* | [A-Za-z]:*) ;; *) lib="$PWD/$lib" ;; esac

perl -e '
  use strict; use warnings;
  require(shift);
  my $mode = shift;
  my $found = 0;
  for my $file (@ARGV) {
    -f $file or do { print STDERR "req-check: $file: not a regular file\n"; exit 2 };
    open(my $fh, "<", $file) or do { print STDERR "req-check: $file: $!\n"; exit 2 };
    my $text = do { local $/; <$fh> // "" };
    close($fh);
    my ($requirements, $error) = ReqReader::requirements($text);
    for my $r (@$requirements) {
      if ($mode eq "attributes") {
        print join("\0", $file, $r->{id}, $r->{struck} ? "retired" : "live", $r->{status}, $r->{verification}), "\0"
          if $r->{complete};
      } elsif (defined $r->{statement}) {
        if ($mode eq "statements") { print "$file\0$r->{id}\0$r->{statement}\0" }
        elsif ($r->{shalls} > 1) { print "$file: $r->{id}: $r->{shalls} \"shall\"s\n"; $found = 1 }
      }
    }
    if (defined $error) { print STDERR "req-check: $file:$error\n"; exit 2 }
  }
  exit($found ? 1 : 0);
' -- "$lib/req-reader.pl" "$mode" "$@"
code=$?
# Any other exit (perl dying, or missing) is an error, never "no findings".
case "$code" in 0|1) exit "$code" ;; *) exit 2 ;; esac
