#!/usr/bin/env bash
# The requirements check, shared by hooks/drift-check.sh and /conform's Check.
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
# first `- Status:` and `- Verification:` attribute lines (trimmed, CR dropped;
# empty when missing), each NUL-terminated, and exits 0: the trace check
# (lib/trace-check.sh) reads requirements with it. Attribute lines count from
# a requirement's `- Status:` to the next heading. Every mode exits 2 on an error: no file given, a NUL byte in a file (it would end a
# --statements field early), a path
# that isn't a readable regular file, or a heading that names a requirement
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
      } elsif (defined $id && $mode eq "findings" && $count > 1) { print "$file: $id: $count \"shall\"s\n"; $found = 1 }
      undef $id;
    };
    # The requirement being read for --attributes: [id, live|retired, status,
    # verification], with $in_attrs set from its `- Status:` line on.
    my ($req, $in_attrs);
    my $close_req = sub {
      print join("\0", $file, map { $_ // "" } @$req[0 .. 3]), "\0" if $req && $mode eq "attributes";
      ($req, $in_attrs) = (undef, 0);
    };
    my $value = sub { my $v = shift; $v =~ s/\A\s+|\s+\z//g; $v };
    while (my $line = <$fh>) {
      $line =~ s/\r?\n\z//;
      $line =~ /\0/ and do { print STDERR "req-check: $file:$.: contains a NUL byte\n"; exit 2 };
      if ($line =~ /^\s*#+\s*(?:~~\s*)?req-/i) {
        $close_statement->();
        $close_req->();
        if ($line =~ /^### ~~(req-[a-z]{3}-[0-9]+)~~: \S/) { $req = [$1, "retired"]; next }
        ($id) = $line =~ /^### (req-[a-z]{3}-[0-9]+): \S/
          or do { print STDERR "req-check: $file:$.: cannot parse requirement heading: $line\n"; exit 2 };
        ($count, $text) = (0, "");
        $req = [$id, "live"];
      } elsif ($line =~ /^#{1,6}\s/) {
        $close_statement->();
        $close_req->();
      } elsif ($line =~ /^- Status:(.*)/) {
        $close_statement->();
        if ($req && !$in_attrs) { $req->[2] = $value->($1); $in_attrs = 1 }
      } elsif ($in_attrs && $line =~ /^- Verification:(.*)/) {
        $req->[3] //= $value->($1);
      } elsif (defined $id) {
        $text .= "$line\n";
        $count++ while $line =~ /\bshall\b/gi;
      }
    }
    $close_statement->();
    $close_req->();
    close($fh);
  }
  exit($found ? 1 : 0);
' -- "$mode" "$@"
code=$?
# Any other exit (perl dying, or missing) is an error, never "no findings".
case "$code" in 0|1) exit "$code" ;; *) exit 2 ;; esac
