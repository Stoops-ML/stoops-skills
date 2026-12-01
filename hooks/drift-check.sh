#!/usr/bin/env bash
# Drift check: a PreToolUse hook for the Bash and PowerShell tools.
#
# A `git commit` by Claude that stages a source file must also change a
# Requirements area file (docs/requirements/*.md other than README.md), or its
# message must end with the trailer "Requirements: unchanged — <reason>".
# Files that can't change behaviour (tests, lockfiles, docs, plumbing, and the
# repo's own docs/requirements/.drift-ignore patterns) don't count as source.
#
# Active only in repos that have docs/requirements/README.md. Everything else
# passes silently: non-commit commands, other git subcommands, other repos.
#
# Needs only bash, git, coreutils and the perl + JSON::PP that ship with Git Bash. Any
# unexpected failure exits non-zero, and hooks.json sets onFailure: "block", so
# a broken hook blocks the commit instead of letting drift through.

set -euo pipefail

# Reads the PreToolUse JSON on stdin and finds the first `git … commit` in
# tool_input.command, tokenizing it with bash or PowerShell quoting rules.
# Prints NUL-terminated key/value pairs: "cwd" once, then for a commit "commit"
# once, "dir" per `git -C <dir>`, and "arg" per argument after `commit`.
PARSE_INPUT=$(cat <<'PERL'
use strict;
use warnings;
use JSON::PP;
use Encode qw(encode);

binmode STDIN;
my $raw = do { local $/; <STDIN> };
my $in = JSON::PP->new->utf8->decode($raw);
my $tool = $in->{tool_name} // '';
my $command = ref $in->{tool_input} eq 'HASH' ? $in->{tool_input}{command} : undef;
my $powershell = $tool eq 'PowerShell';

sub out { print encode('UTF-8', "$_[0]\0$_[1]\0") }

out('cwd', $in->{cwd} // '.');
exit 0 unless defined $command && !ref $command;

# Split into segments (lists of words) at && || ; | & and newlines.
my @segments = ([]);
my ($word, $in_word) = ('', 0);
my $end_word = sub {
  push @{ $segments[-1] }, $word if $in_word;
  ($word, $in_word) = ('', 0);
};
my @c = split //, $command;
for (my $i = 0; $i < @c; $i++) {
  my $ch = $c[$i];
  if ($ch eq "'") {
    $in_word = 1;
    while (++$i < @c) {
      if ($c[$i] eq "'") {
        if ($powershell && $i + 1 < @c && $c[$i + 1] eq "'") { $word .= "'"; $i++; next }
        last;
      }
      $word .= $c[$i];
    }
  } elsif ($ch eq '"') {
    $in_word = 1;
    while (++$i < @c) {
      my $d = $c[$i];
      last if $d eq '"' && !($powershell && $i + 1 < @c && $c[$i + 1] eq '"');
      if ($d eq '"') { $word .= '"'; $i++; next }
      if (!$powershell && $d eq '\\' && $i + 1 < @c && $c[$i + 1] =~ /[\\"\$`\n]/) {
        $i++;
        $word .= $c[$i] unless $c[$i] eq "\n";
        next;
      }
      if ($powershell && $d eq '`' && $i + 1 < @c) {
        $i++;
        my %esc = (n => "\n", t => "\t", r => "\r", 0 => "\0");
        $word .= $esc{ $c[$i] } // $c[$i];
        next;
      }
      $word .= $d;
    }
  } elsif ((!$powershell && $ch eq '\\') || ($powershell && $ch eq '`')) {
    $in_word = 1;
    $i++;
    $word .= $c[$i] if $i < @c && $c[$i] ne "\n";
  } elsif ($ch =~ /[;&|\n]/) {
    $end_word->();
    $i++ if $i + 1 < @c && $c[$i + 1] eq $ch && $ch =~ /[&|]/;
    push @segments, [];
  } elsif ($ch =~ /\s/) {
    $end_word->();
  } else {
    $in_word = 1;
    $word .= $ch;
  }
}
$end_word->();

for my $seg (@segments) {
  my @w = @$seg;
  shift @w while @w && $w[0] =~ /^[A-Za-z_][A-Za-z0-9_]*=/;   # VAR=value prefixes
  next unless @w && $w[0] =~ m{(?:^|[/\\])git(?:\.exe)?$}i;
  shift @w;
  my @dirs;
  while (@w && $w[0] =~ /^-/) {
    my $opt = shift @w;
    if ($opt eq '-C') { push @dirs, shift(@w) // '' }
    elsif ($opt =~ /^(?:-c|--git-dir|--work-tree|--namespace|--config-env)$/) { shift @w }
  }
  next unless @w && $w[0] eq 'commit';
  shift @w;
  out('commit', '');
  out('dir', $_) for @dirs;
  out('arg', $_) for @w;
  last;
}
PERL
)

# Reads a commit message on stdin. Exits 0 if its last non-blank line is the
# "Requirements: unchanged — <reason>" trailer, 1 otherwise.
HAS_TRAILER=$(cat <<'PERL'
binmode STDIN;
my $msg = do { local $/; <STDIN> };
my @lines = grep { /\S/ } split /\r?\n/, $msg;
exit(@lines && $lines[-1] =~ /^Requirements:[ \t]*unchanged[ \t]+\xE2\x80\x94[ \t]+\S/ ? 0 : 1);
PERL
)

# Prints the PreToolUse deny JSON for the UTF-8 reason in $1.
DENY_JSON=$(cat <<'PERL'
use JSON::PP;
use Encode qw(decode);
binmode STDOUT;
print JSON::PP->new->utf8->canonical->encode({
  hookSpecificOutput => {
    hookEventName            => 'PreToolUse',
    permissionDecision       => 'deny',
    permissionDecisionReason => decode('UTF-8', $ARGV[0]),
  },
});
PERL
)

deny() {
  perl -e "$DENY_JSON" "$1"
  exit 0
}

cwd=""
is_commit=0
dirs=()
args=()
while IFS= read -r -d '' key && IFS= read -r -d '' value; do
  case "$key" in
    cwd) cwd="$value" ;;
    commit) is_commit=1 ;;
    dir) dirs+=("$value") ;;
    arg) args+=("$value") ;;
  esac
done < <(perl -e "$PARSE_INPUT")
wait $!   # a parse failure must fail the hook, not read as "no commit"

[ "$is_commit" -eq 1 ] || exit 0

# On Windows, paths arrive as C:\... even under Git Bash.
to_posix() {
  if command -v cygpath >/dev/null 2>&1; then cygpath -u "$1"; else printf '%s' "$1"; fi
}
cd "$(to_posix "$cwd")"
for dir in "${dirs[@]+"${dirs[@]}"}"; do
  cd "$(to_posix "$dir")" || exit 0   # git -C would fail on a missing directory too
done

# Not a git repo, or the workflow isn't adopted here: nothing to check.
repo_root="$(git rev-parse --show-toplevel 2>/dev/null)" || exit 0
[ -f "$repo_root/docs/requirements/README.md" ] || exit 0

# The commit message, from -m / --message (several are joined as paragraphs).
message=""
add_paragraph() {
  if [ -n "$message" ]; then message+=$'\n\n'; fi
  message+="$1"
}
for ((i = 0; i < ${#args[@]}; i++)); do
  arg="${args[$i]}"
  case "$arg" in
    -m | --message)
      i=$((i + 1))
      add_paragraph "${args[$i]-}"
      ;;
    --message=*) add_paragraph "${arg#--message=}" ;;
    -m*) add_paragraph "${arg#-m}" ;;
  esac
done

# Sort the staged files into area files and source files.
area_changed=0
sources=()
while IFS= read -r -d '' path; do
  case "$path" in
    docs/requirements/README.md) sources+=("$path") ;;
    docs/requirements/*/*) sources+=("$path") ;;
    docs/requirements/*.md) area_changed=1 ;;
    *) sources+=("$path") ;;
  esac
done < <(git -C "$repo_root" -c core.quotePath=false diff --cached --name-only -z)
wait $!

[ "$area_changed" -eq 0 ] || exit 0
[ "${#sources[@]}" -gt 0 ] || exit 0

# Drop exempt files: ones that can't change behaviour.
DEFAULT_EXEMPT='# Tests
test/
tests/
__tests__/
*.test.*
*.spec.*
*_test.*
test_*.*
# Lockfiles
*.lock
package-lock.json
pnpm-lock.yaml
uv.lock
Cargo.lock
go.sum
# Docs
*.md
/docs/**
/.scratch/**
# Plumbing
.gitignore
.gitattributes
.editorconfig
/.github/**
/.claude/**
LICENSE*'

# git's own gitignore matcher, in an empty scratch repo so that the checked
# repo's .gitignore files and exclude settings play no part.
scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT
git init -q "$scratch"

# Prints, NUL-terminated, the sources that match the gitignore patterns in $1.
matching_sources() {
  printf '%s\n' "$1" > "$scratch/.git/info/exclude"
  local status=0
  printf '%s\0' "${sources[@]}" |
    git -C "$scratch" -c core.excludesFile= -c core.ignoreCase=false \
      check-ignore --no-index --stdin -z || status=$?
  [ "$status" -le 1 ]   # 1 just means nothing matched
}

declare -A exempt=()
add_exempt() {
  while IFS= read -r -d '' path; do
    exempt["$path"]=1
  done < <(matching_sources "$1")
  wait $!
}
add_exempt "$DEFAULT_EXEMPT"

# The repo's own patterns, matched separately so that a negation there can't
# re-include a default: they add to the defaults, never replace them. Read from
# HEAD, not the index, so a commit can't exempt its own files.
if drift_ignore="$(git -C "$repo_root" show HEAD:docs/requirements/.drift-ignore 2>/dev/null)"; then
  add_exempt "$drift_ignore"
fi

checked_sources=()
for path in "${sources[@]}"; do
  [ -n "${exempt["$path"]+set}" ] || checked_sources+=("$path")
done

[ "${#checked_sources[@]}" -gt 0 ] || exit 0
if printf '%s' "$message" | perl -e "$HAS_TRAILER"; then
  exit 0
fi

source_summary="${checked_sources[0]}"
if [ "${#checked_sources[@]}" -ge 2 ]; then source_summary+=", ${checked_sources[1]}"; fi
if [ "${#checked_sources[@]}" -gt 2 ]; then source_summary+=", +$((${#checked_sources[@]} - 2)) more"; fi

deny "Drift check: this commit changes source files ($source_summary) but no Requirements area file in docs/requirements/. Update the affected requirement in this same commit, or, if observable behaviour doesn't change, end the message with the trailer \"Requirements: unchanged — <reason>\"."
