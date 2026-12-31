# Run by the drift check (hooks/drift-check.sh) as perl -e.
#
# Reads a commit message on stdin, adds the --trailer values given as arguments
# the way git does, and looks in the message's closing paragraphs for
# "Requirements: unchanged — <reason>" (`-` or `--` in place of the em dash),
# with a reason of at least three words. Exits 0 for one that names no Area.
# Failing that it collects the ones that name an Area,
# "Requirements: unchanged (xxx) — <reason>", and each
# "Requirements: restored — req-xxx-nnn"; with any, it prints a line for each,
# "unchanged xxx" or "restored req-xxx-nnn", and exits 10 (the caller checks
# the IDs name active requirements). With none it exits 2 if a
# "Requirements: unchanged" line appears anywhere else or malformed, 3 for such
# a "restored" line, and 1 if there's neither. (Exit 10 is just a code that
# can't be mistaken for a crash: perl dies with 255, and 1-3 already mean "no
# trailer", "bad unchanged" and "bad restored".) A trailer paragraph is one,
# other than the subject paragraph, whose every line is "Token: value" or a
# folded continuation of one. The closing paragraphs are the unbroken run of
# them at the end of the message, so a blank line between the Requirements
# trailer and the attribution lines is fine. git adds --trailer values to the
# last paragraph if it is a trailer paragraph, else in a new one.
binmode STDIN;
my $msg = do { local $/; <STDIN> };
my (@paragraphs, $current);
for (split /\r?\n/, $msg) {
  if (/^\s*$/) { undef $current; next }
  push @paragraphs, ($current = []) unless $current;
  push @$current, $_;
}
my $trailer_line = qr/^[A-Za-z0-9-]+[ \t]*:/;
my $is_trailer_paragraph = sub {
  my @block = @_;
  @block && $block[0] =~ $trailer_line && !grep { $_ !~ $trailer_line && !/^[ \t]+\S/ } @block;
};
if (@ARGV) {
  if (@paragraphs >= 2 && $is_trailer_paragraph->(@{ $paragraphs[-1] })) { push @{ $paragraphs[-1] }, @ARGV }
  else { push @paragraphs, [@ARGV] }
}
my @closing;
for my $paragraph (reverse @paragraphs[1 .. $#paragraphs]) {
  last unless $is_trailer_paragraph->(@$paragraph);
  unshift @closing, @$paragraph;
}
my @named;
for (@closing) {
  next unless /^Requirements:[ \t]*unchanged(?:[ \t]*\(([a-z]{3})\))?[ \t]+(?:\xE2\x80\x94|--?)[ \t]+(.*)$/;
  my ($code, $reason) = ($1, $2);
  my @words = split ' ', $reason;
  next unless @words >= 3;
  exit 0 unless defined $code;
  push @named, $code;
}
my @restored;
for (@closing) {
  push @restored, $1 if /^Requirements:[ \t]*restored[ \t]+(?:\xE2\x80\x94|--?)[ \t]+(req-[a-z]{3}-[0-9]{3})[ \t]*$/;
}
my @lines = map { @$_ } @paragraphs;
exit 2 if !@named && grep { /^[ \t]*Requirements[ \t]*:[ \t]*unchanged\b/i } @lines;
if (@named || @restored) {
  print "unchanged $_\n" for @named;
  print "restored $_\n" for @restored;
  exit 10;
}
exit(grep(/^[ \t]*Requirements[ \t]*:[ \t]*restored\b/i, @lines) ? 3 : 1);
# end of program
