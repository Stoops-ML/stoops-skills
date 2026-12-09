#!/usr/bin/env bash
# The requirements check, shared by hooks/drift-check.sh and /conform's Check.
# Reports every requirement whose Statement (the text between its `### req-…`
# heading and its first attribute line, `- Status:`) has more than one
# whole-word, case-insensitive "shall":
#   bash lib/req-check.sh <area-file>...
#   bash lib/req-check.sh --statements <area-file>...
# Prints one line per finding, `<file>: <req-id>: <n> "shall"s`, and exits 1
# when there is any finding, 0 when none. With --statements it prints, for
# every live requirement, `<file>`, `<req-id>` and its Statement (CR dropped,
# outer whitespace trimmed), each NUL-terminated, and exits 0: the drift check
# compares Statements with it, so both read the same boundaries. Either way it
# exits 2 on an error: no file given, a NUL byte in a file (it would end a
# --statements field early), a path
# that isn't a readable regular file, or a heading that names a requirement
# (any `#`s, then `req-` or `~~req-`, in any case) but isn't exactly
# `### req-xxx-nnn: <title>` or `### ~~req-xxx-nnn~~: <title>`.
# Retired requirements (`### ~~req-…~~`) have no Statement to check.
# A later file's error still exits 2 after earlier files' findings are printed.
# Runtime: bash and perl, as for the drift check.

set -u
mode=findings
if [ "${1:-}" = --statements ]; then mode=statements; shift; fi
[ "$#" -gt 0 ] || { echo "usage: req-check.sh [--statements] <area-file>..." >&2; exit 2; }

perl -e '
  use strict; use warnings;
  my $mode = shift;
  my $found = 0;
  for my $file (@ARGV) {
    -f $file or do { print STDERR "req-check: $file: not a regular file\n"; exit 2 };
    open(my $fh, "<", $file) or do { print STDERR "req-check: $file: $!\n"; exit 2 };
    my ($id, $count, $text);
    my $close_statement = sub {
      if (defined $id && $mode eq "statements") {
        $text =~ s/\A\s+|\s+\z//g;
        print "$file\0$id\0$text\0";
      } elsif (defined $id && $count > 1) { print "$file: $id: $count \"shall\"s\n"; $found = 1 }
      undef $id;
    };
    while (my $line = <$fh>) {
      $line =~ s/\r?\n\z//;
      $line =~ /\0/ and do { print STDERR "req-check: $file:$.: contains a NUL byte\n"; exit 2 };
      if ($line =~ /^\s*#+\s*(?:~~\s*)?req-/i) {
        $close_statement->();
        next if $line =~ /^### ~~req-[a-z]{3}-[0-9]+~~: \S/;
        ($id) = $line =~ /^### (req-[a-z]{3}-[0-9]+): \S/
          or do { print STDERR "req-check: $file:$.: cannot parse requirement heading: $line\n"; exit 2 };
        ($count, $text) = (0, "");
      } elsif ($line =~ /^#{1,6}\s/ || $line =~ /^- Status:/) {
        $close_statement->();
      } elsif (defined $id) {
        $text .= "$line\n";
        $count++ while $line =~ /\bshall\b/gi;
      }
    }
    $close_statement->();
    close($fh);
  }
  exit($found ? 1 : 0);
' -- "$mode" "$@"
code=$?
# Any other exit (perl dying, or missing) is an error, never "no findings".
case "$code" in 0|1) exit "$code" ;; *) exit 2 ;; esac
