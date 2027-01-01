#!/usr/bin/env bash
# Drift check: a PreToolUse hook for the Bash and PowerShell tools.
#
# A `git commit` by Claude that stages a source file must also change a
# Requirements area file (docs/requirements/*.md other than README.md), or its
# message's closing paragraphs (the unbroken run of trailer-only paragraphs
# that ends it) must hold "Requirements: unchanged — <reason>"
# (no observable change) or "Requirements: restored — req-xxx-nnn" (a fix that
# brings the code back in line with that active, unchanged requirement).
# Files that can't change behaviour (tests, lockfiles, docs, plumbing, and the
# repo's own docs/requirements/.drift-ignore patterns) don't count as source.
# Where the requirements README's Area table gives an Area source paths, each
# Area whose source is staged answers for itself: with a change to its area
# file, a "restored" trailer naming one of its requirements, or an "unchanged"
# trailer that names it, as in "Requirements: unchanged (xxx) — <reason>", or
# names none. Source no Area claims takes any trailer, or an area file of the
# conformed Component it belongs to (the root's when it is in none). Ownership
# of a path HEAD (an amend: HEAD's parent) has is read from the table there,
# and of any other path from the staged table.
# A subfolder with its own requirements README is a conformed Component
# (lib/components.pl). Its table, read with the root's as one set, has paths
# relative to it, and a source file is claimed only by the table of the nearest
# such folder above it, or the root's. A Component table that can't be read or
# parsed, and an Area code that two tables use, deny the commit.
# .scratch/ at any depth and each conformed Component's docs/ are exempt, and a
# Component's .drift-ignore, read from HEAD like the root's, exempts only files
# that belong to it.
# Such a commit is also denied, whatever its trailers say, when the staged table
# still gives a path whose last file the commit removes, or when it renames a
# file from an owned path to one no Area claims.
# A commit that stages an area file is denied when a requirement it adds, or
# whose Statement it changes, has more than one "shall" (lib/req-check.sh).
# A commit that stages an area file, the requirements README or a test file is
# denied when the index has a broken trace that the base doesn't, or lists a
# new test whose name has no live Requirement ID (lib/trace-check.sh); no
# trailer overrides it.
# A commit that finishes a merge is held only to what the resolution wrote:
# files matching neither the other branch nor git's own automatic merge.
# Commits the hook can't fully see (-a, paths, staging in the same command, or
# a message only an editor would supply) are denied with the fix. A message
# fed to `-F -` is read from a heredoc on the commit and from no other standard
# input.
#
# Active only in repos that have docs/requirements/README.md. Everything else
# passes silently: non-commit commands, other git subcommands, other repos.
# A command the shell runs from a substitution ($(…), `…`, PowerShell's @(…)),
# quoted or not, is read like any other.
# The repo is the one the commit goes to: cd, pushd, Set-Location and git -C
# with a literal path are followed. When the directory can't be worked out, the
# commit is denied if the session's directory is in an active repo.
#
# Needs only bash, git, coreutils and the perl + JSON::PP that ship with Git Bash. Any
# unexpected failure exits non-zero, and hooks.json sets onFailure: "block", so
# a broken hook blocks the commit instead of letting drift through.

set -euo pipefail

# The hook runs on every shell command, so one with no "commit" in it exits
# here, before anything else starts. Only input that looks like a whole JSON
# object may: empty or cut-off input goes on to perl, which fails on it. A
# command that spells the word in pieces (git com''mit) is a documented limit.
input="$(cat)"   # a failed read fails the hook
[[ "$input" != '{'*'}' || "$input" == *commit* ]] || exit 0

# The plugin's lib/. No dirname: each program start costs on Git Bash.
LIB="${BASH_SOURCE[0]%/*}"
[ "$LIB" != "${BASH_SOURCE[0]}" ] || LIB=.
LIB+=/../lib

# Reads the Perl program lib/$2 into the variable $1, to run with perl -e. All
# are read up front, with builtins (no process start). One that is missing,
# unreadable or cut short (its last line isn't "# end of program") blocks the
# commit here, with exit 2: run as a file it could exit with a status the hook
# reads as an answer, and one with only its comments left would pass everything.
load_program() {
  unset -v "$1"   # a failed redirect skips read: an inherited value would run
  IFS= read -r -d '' "$1" 2>/dev/null < "$LIB/$2" || :   # 1 at EOF
  [[ "${!1-}" == *$'\n# end of program\n' ]] || {
    echo "Drift check can't read its program file (lib/$2 in the plugin). Reinstall the plugin." >&2
    exit 2
  }
}
load_program PARSE_INPUT parse-command.pl
load_program TRAILER_CHECK trailer-check.pl
load_program REQ_READER req-reader.pl
load_program COMPONENTS components.pl
load_program DENY_JSON deny-json.pl

deny() {
  perl -e "$DENY_JSON" "$1"
  exit 0
}

cwd=""
commits=0
steps=()   # "dir <path>", "nodir" and "commit", in order
messages=()
files=()
reuses=()
trailers=()
has_stdin=0
stdin_message=""
amend=0
no_edit=0
unseeable=0
unreadable=0
while IFS= read -r -d '' key && IFS= read -r -d '' value; do
  case "$key" in
    cwd) cwd="$value" ;;
    commit) commits=$((commits + 1)); steps+=(commit) ;;
    dir) steps+=("dir $value") ;;
    nodir) steps+=(nodir) ;;
    message) messages+=("$value") ;;
    file) files+=("$value") ;;
    reuse) reuses+=("$value") ;;
    trailer) trailers+=("$value") ;;
    stdin) has_stdin=1 stdin_message="$value" ;;
    amend) amend=1 ;;
    no_edit) no_edit=1 ;;
    unseeable) unseeable=1 ;;
    unreadable) unreadable=1 ;;
  esac
done < <(perl -e "$PARSE_INPUT" <<<"$input")
wait $!   # a parse failure must fail the hook, not read as "no commit"

[ "$commits" -gt 0 ] || exit 0

# On Windows, paths arrive as C:\... even under Git Bash.
to_posix() {
  if command -v cygpath >/dev/null 2>&1; then cygpath -u "$1"; else printf '%s' "$1"; fi
}
# Whether the current directory is in a repo that has adopted the workflow;
# sets repo_root.
adopted() {
  repo_root="$(git rev-parse --show-toplevel 2>/dev/null)" || return 1
  [ -f "$repo_root/docs/requirements/README.md" ]
}

# Walk each commit's steps from the session's directory. A commit whose
# directory can't be worked out is denied if the session is in an adopted repo;
# otherwise the check runs in the adopted repo a commit goes to, if any. An
# absolute path finds the way again.
session="$(to_posix "$cwd")"
cd "$session"
checked=""
known=1
for step in "${steps[@]}"; do
  case "$step" in
    commit)
      if [ "$known" -eq 0 ]; then
        cd "$session"
        ! adopted || deny "Drift check can't work out which directory this commit goes to. Commit with a literal path, such as git -C /path/to/repo commit -m \"…\"."
      elif [ -z "$checked" ] && adopted; then
        checked="$PWD" checked_root="$repo_root"
      fi
      cd "$session"
      known=1
      ;;
    nodir) known=0 ;;
    "dir ") ;;   # git -C "" stays put
    *)
      dir="${step#dir }"
      case "$dir" in
        /* | [A-Za-z]:[/\\]*) known=1 ;;
      esac
      if [ "$known" -eq 1 ]; then CDPATH='' cd -- "$(to_posix "$dir")" >/dev/null 2>&1 || known=0; fi
      ;;
  esac
done

# No adopted repo gets a commit: nothing to check.
[ -n "$checked" ] || exit 0
cd "$checked"
repo_root="$checked_root"

if [ "$unseeable" -eq 1 ]; then
  deny "Drift check can't see what this commit will include. Stage files with git add in a separate command, then run git commit -m \"…\" with no paths and no -a."
fi

deny_no_message() {
  deny "Drift check needs the commit message up front. Pass it with -m or -F (or -C / --no-edit)."
}
[ "$unreadable" -eq 0 ] || deny_no_message

# The commit message, from where git takes it: -m (several are joined as
# paragraphs), else -F, else -C, else HEAD's when amending. --no-edit alone
# has no message to read here. Anything else would open an editor, and
# Claude's Bash tool sets GIT_EDITOR=true, so the hook can't see the message.
# A file or commit that can't be read fails the hook, blocking the commit.
message=""
if [ "${#messages[@]}" -gt 0 ]; then
  for paragraph in "${messages[@]}"; do
    if [ -n "$message" ]; then message+=$'\n\n'; fi
    message+="$paragraph"
  done
elif [ "${#files[@]}" -gt 0 ]; then
  message_file="${files[-1]}"
  if [ "$message_file" = - ]; then
    [ "$has_stdin" -eq 1 ] || deny_no_message
    message="$stdin_message"
  else
    message="$(cat -- "$(to_posix "$message_file")")"
  fi
elif [ "${#reuses[@]}" -gt 0 ]; then
  reuse="${reuses[-1]}"
  case "$reuse" in -*) exit 1 ;; esac   # a revision, never an option
  message="$(git log -1 --format=%B "$reuse" --)"
elif [ "$amend" -eq 1 ]; then
  message="$(git log -1 --format=%B HEAD --)"
elif [ "$no_edit" -eq 0 ]; then
  deny_no_message
fi

# An amend replaces HEAD, so it's checked from HEAD's parent (or, for a root
# commit, the empty tree) to the index.
diff_base=()
if [ "$amend" -eq 1 ]; then
  if parent="$(git rev-parse -q --verify 'HEAD~1^{commit}')"; then
    diff_base=("$parent")
  else
    diff_base=("$(git hash-object -t tree /dev/null)")
  fi
fi

REQ_CHECK="$LIB/req-check.sh"
# The rules for area files, test files and pattern matching, shared with the
# trace check.
. "$LIB/paths.sh"

# A staged area file req-check can't read (such as a heading it can't parse):
# the count failed, so the commit is denied with req-check's reason. Called
# from check_shalls; reads its staged_path (file number → repo path), and
# $scratch/req-check.err, where its req-check calls write stderr.
deny_unreadable_area() {
  local reason i
  reason="$(cat "$scratch/req-check.err")"
  for i in "${!staged_path[@]}"; do
    reason="${reason//"$scratch/index/$i:"/"${staged_path[$i]}:"}"
  done
  deny "Drift check can't count \"shall\"s in the staged area files ($reason). Fix the file and stage it again."
}

# Set by find_resolution. merge_parents: the commits being merged into HEAD,
# when this commit finishes a merge. resolution_found: 1 when git's automatic
# merge was computed, and then resolution holds the source paths and area files
# the resolution wrote.
merge_parents=()
resolution_found=0
resolution_sources=()
resolution_areas=()
attr_source=""   # the commit scratch_merge_git reads attributes from

# Makes an empty repo at $1 that borrows the checked repo's objects and uses
# its object format. Call it in a subshell, after clear_git_env.
borrow_repo() {
  local objects format init=(--template=)
  objects="$(git -C "$repo_root" rev-parse --path-format=absolute --git-path objects)"
  # Asked for only when it isn't the default, which a git too old to say has.
  format="$(git -C "$repo_root" rev-parse --show-object-format)"
  [ "$format" != sha256 ] || init+=(--object-format=sha256)
  clear_git_env
  # Chained: set -e is off when the caller tests the result.
  git init -q "${init[@]}" "$1" &&
    mkdir -p "$1/.git/objects/info" &&
    printf '%s\n' "$objects" > "$1/.git/objects/info/alternates"
}

# git in the scratch repo where the automatic merge is made. It reads no config
# from the checked repo or the machine, so only git's built-in merge drivers
# run, and it's the same on every OS. Attributes come from the commit in
# attr_source alone, never from what's staged or in the working tree (git before
# 2.41 ignores it and reads none, which is stricter).
scratch_merge_git() (
  clear_git_env
  GIT_ATTR_SOURCE="$attr_source" GIT_ATTR_NOSYSTEM=1 GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null \
    git -C "$scratch/merge" -c core.attributesFile=/dev/null -c core.ignoreCase=false "$@"
)

# The paths that differ between tree-ish $1 and tree $2, NUL-terminated.
tree_paths() {
  scratch_merge_git diff-tree -r -z --name-only --no-renames "$1" "$2"
}

# Fills merge_parents when this commit finishes a merge, and, for a merge of one
# branch whose automatic merge git can compute, the resolution. An octopus,
# unrelated histories and a git without `merge-tree --write-tree` (before 2.38)
# leave resolution_found at 0, so the commit gets the ordinary check. Anything
# else that goes wrong fails the hook.
find_merge_parents() {
  local file head parent heads=()
  [ "$amend" -eq 0 ] || return 0   # git refuses to amend during a merge
  file="$(git -C "$repo_root" rev-parse --path-format=absolute --git-path MERGE_HEAD)"
  [ -f "$file" ] || return 0
  mapfile -t heads < "$file"
  [ "${#heads[@]}" -gt 0 ] || exit 1
  for head in "${heads[@]}"; do
    parent="$(git -C "$repo_root" rev-parse --verify "$head^{commit}")"
    merge_parents+=("$parent")
  done
}

find_resolution() {
  local ours theirs index_tree version auto path status=0
  [ "${#merge_parents[@]}" -eq 1 ] || return 0   # no merge, or an octopus
  theirs="${merge_parents[0]}"
  version="$(git version)"
  [[ "$version" =~ ^git\ version\ ([0-9]+)\.([0-9]+) ]] || exit 1
  if [ "${BASH_REMATCH[1]}" -lt 2 ] || { [ "${BASH_REMATCH[1]}" -eq 2 ] && [ "${BASH_REMATCH[2]}" -lt 38 ]; }; then
    return 0
  fi
  ours="$(git -C "$repo_root" rev-parse --verify 'HEAD^{commit}')"
  git -C "$repo_root" merge-base "$ours" "$theirs" >/dev/null || status=$?
  [ "$status" -ne 1 ] || return 0   # unrelated histories
  [ "$status" -eq 0 ] || exit 1
  index_tree="$(git -C "$repo_root" write-tree)"

  (borrow_repo "$scratch/merge")
  attr_source="$ours"
  # Exit 1 is a merge with conflicts, or an error that prints no tree. The
  # output is the merged tree, then each conflicted path.
  status=0
  scratch_merge_git merge-tree --write-tree -z --name-only --no-messages "$ours" "$theirs" \
    > "$scratch/auto-merge" || status=$?
  [ "$status" -le 1 ] || exit 1

  # A path in the resolution differs from the other branch and from the
  # automatic merge. A conflicted path has no automatic merge to match. An area
  # file must also differ from HEAD: the resolution has to have changed it.
  declare -A differs_from_auto=() differs_from_head=()
  {
    IFS= read -r -d '' auto
    while IFS= read -r -d '' path; do differs_from_auto["$path"]=1; done
  } < "$scratch/auto-merge"
  [[ "$auto" =~ ^[0-9a-f]+$ ]] || exit 1
  while IFS= read -r -d '' path; do
    differs_from_auto["$path"]=1
  done < <(tree_paths "$auto" "$index_tree")
  wait $!
  while IFS= read -r -d '' path; do
    differs_from_head["$path"]=1
  done < <(tree_paths "$ours" "$index_tree")
  wait $!
  while IFS= read -r -d '' path; do
    [ -n "${differs_from_auto["$path"]+set}" ] || continue
    if ! is_any_area_file "$path"; then
      resolution_sources+=("$path")
    elif [ -n "${differs_from_head["$path"]+set}" ]; then
      resolution_areas+=("$path")
    fi
  done < <(tree_paths "$theirs" "$index_tree")
  wait $!
  resolution_found=1
}

# Denies the commit when a requirement in a staged area file has more than one
# "shall", counted by lib/req-check.sh on the staged blob, unless the same ID
# has the same Statement in an area file at a base (HEAD, or HEAD's parent when
# amending, plus the other parents when finishing a merge): old violations the
# commit doesn't write don't block it.
check_shalls() {
  local path file id n=0 status=0 findings
  declare -A deleted=()
  while IFS= read -r -d '' path; do
    deleted["$path"]=1
  done < <(git -C "$repo_root" -c core.quotePath=false diff --cached --name-only -z --no-renames --diff-filter=D "${diff_base[@]+"${diff_base[@]}"}" --)
  wait $!
  local staged=() staged_path=()
  mkdir "$scratch/index"
  for path in "${staged_areas[@]}"; do
    [ -z "${deleted["$path"]+set}" ] || continue
    n=$((n + 1))
    git -C "$repo_root" cat-file blob ":$path" > "$scratch/index/$n"
    staged+=("$scratch/index/$n")
    staged_path[$n]="$path"
  done
  [ "${#staged[@]}" -gt 0 ] || return 0
  findings="$(bash "$REQ_CHECK" "${staged[@]}" 2>"$scratch/req-check.err")" || status=$?
  [ "$status" -ne 0 ] || return 0
  [ "$status" -eq 1 ] || deny_unreadable_area

  # Each staged Statement, by file number and ID. An ID twice in one file
  # never matches the base, so neither copy passes as unchanged.
  local statement
  declare -A staged_statement=()
  while IFS= read -r -d '' file && IFS= read -r -d '' id && IFS= read -r -d '' statement; do
    if [ -n "${staged_statement["${file##*/} $id"]+set}" ]; then statement=$'\n'duplicate; fi
    staged_statement["${file##*/} $id"]="$statement"
  done < <(bash "$REQ_CHECK" --statements "${staged[@]}" 2>"$scratch/req-check.err")
  wait $! || deny_unreadable_area

  # Every Statement in the bases' area files, by ID and text, so a requirement
  # moved unchanged between files isn't a change. A base whose area files
  # can't be read counts as having none: stricter, never looser.
  local base bases=() mode type object k=0 b=0 base_files=()
  declare -A base_statement=()
  if [ "$amend" -eq 1 ]; then
    bases=("${diff_base[0]}")
  elif git -C "$repo_root" rev-parse -q --verify 'HEAD^{commit}' >/dev/null; then
    bases=(HEAD)
  fi
  bases+=("${merge_parents[@]+"${merge_parents[@]}"}")
  for base in "${bases[@]+"${bases[@]}"}"; do
    b=$((b + 1)) k=0 base_files=()
    mkdir "$scratch/base-$b"
    while IFS=$' \t' read -r -d '' mode type object path; do
      is_any_area_file "$path" && [ "$type" = blob ] || continue
      k=$((k + 1))
      git -C "$repo_root" cat-file blob "$object" > "$scratch/base-$b/$k"
      base_files+=("$scratch/base-$b/$k")
    done < <(git -C "$repo_root" -c core.quotePath=false ls-tree -z "$base" -- "${area_dirs[@]}")
    wait $!
    [ "${#base_files[@]}" -gt 0 ] || continue
    bash "$REQ_CHECK" --statements "${base_files[@]}" > "$scratch/base-$b.statements" 2>/dev/null || continue
    while IFS= read -r -d '' file && IFS= read -r -d '' id && IFS= read -r -d '' statement; do
      base_statement["$id"$'\n'"$statement"]=1
    done < "$scratch/base-$b.statements"
  done

  local list="" line count
  while IFS= read -r line; do
    [[ "$line" =~ ^(.*):\ (req-[a-z]{3}-[0-9]+):\ ([0-9]+)\ \"shall\"s$ ]] || exit 1
    file="${BASH_REMATCH[1]##*/}" id="${BASH_REMATCH[2]}" count="${BASH_REMATCH[3]}"
    [ -n "${staged_statement["$file $id"]+set}" ] || exit 1
    [ -z "${base_statement["$id"$'\n'"${staged_statement["$file $id"]}"]+set}" ] || continue
    [ -z "$list" ] || list+="; "
    list+="${staged_path[$file]}: $id: $count \"shall\"s"
  done <<< "$findings"
  [ -n "$list" ] || return 0
  deny "Drift check: a requirement this commit adds or rewrites has more than one \"shall\" ($list). Split it into requirements with one \"shall\" each; error or rejection behaviour is its own requirement."
}

TRACE_CHECK="$LIB/trace-check.sh"

# Denies the commit when the index has a broken trace (lib/trace-check.sh)
# that no base has (HEAD, or HEAD's parent when amending, plus the other parents
# when finishing a merge): breakage the commit doesn't add doesn't block it. The
# trace check decides whether the staged files can change a trace at all. A
# trace check error on the index denies; one on a base counts as no findings
# there: stricter, never looser.
check_traces() {
  local index_tree base_tree status=0 findings line list=""
  index_tree="$(git -C "$repo_root" write-tree)"
  if [ "$amend" -eq 1 ]; then
    base_tree="${diff_base[0]}"
  elif ! base_tree="$(git -C "$repo_root" rev-parse -q --verify 'HEAD^{tree}')"; then
    base_tree="$(git hash-object -t tree /dev/null)"
  fi

  findings="$(cd "$repo_root" && bash "$TRACE_CHECK" "$index_tree" "$base_tree" \
    "${merge_parents[@]+"${merge_parents[@]}"}" 2> "$scratch/trace.err")" || status=$?
  [ "$status" -ne 0 ] || return 0
  # Exit 1 always comes with findings; without any it's an error, not a pass.
  if [ "$status" -ne 1 ] || [ -z "$findings" ]; then
    deny "Drift check can't run the trace check on the staged files ($(cat "$scratch/trace.err")). Fix the cause and stage it again."
  fi

  while IFS= read -r line; do
    [ -z "$list" ] || list+="; "
    list+="$line"
  done <<< "$findings"
  deny "Drift check: this commit breaks a trace between docs/requirements/ and the tests ($list). Fix each one in this same commit: point the Verification at the test's current path and name, cite a live Requirement ID, put one in a new test's name, or give an implemented requirement a test. No trailer overrides this."
}

scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT

readme=docs/requirements/README.md

# The tree that holds what the commit builds on: HEAD, or HEAD's parent when
# amending; empty before the first commit.
table_base=""
if [ "$amend" -eq 1 ]; then
  table_base="${diff_base[0]}"
elif git -C "$repo_root" rev-parse -q --verify 'HEAD^{commit}' >/dev/null; then
  table_base=HEAD
fi
find_merge_parents

# Every Area table the commit is judged by, read in one go: the staged one
# (tree 0), the base's, HEAD's when that isn't the base, and each merged
# commit's. A tree is referred to by its place in trees.
trees=("")
base_at=""
head_at=""
parents_at=()
if [ -n "$table_base" ]; then base_at="${#trees[@]}"; trees+=("$table_base"); fi
if [ "$amend" -eq 1 ]; then head_at="${#trees[@]}"; trees+=(HEAD); else head_at="$base_at"; fi
for parent in "${merge_parents[@]+"${merge_parents[@]}"}"; do
  parents_at+=("${#trees[@]}")
  trees+=("$parent")
done

# Runs after lib/req-reader.pl and lib/components.pl. Prints the trees' records,
# each field NUL-terminated: "dir <tree> <folder>", "area <tree> <folder> <code>
# <area file> <patterns, one per line>", "error <tree> <README> <reason>", and,
# "ignore <tree> <folder> <patterns>" for each drift ignore file, and, for an
# Area code two staged tables use, "duplicate <code> <READMEs>".
PRINT_TABLES='
binmode STDOUT;
my ($root, $scratch, @trees) = @ARGV;
my @read = Components::read($root, $scratch, @trees);
sub record { print map { "$_\0" } @_ }
for my $k (0 .. $#read) {
  record("dir", $k, $_) for @{ $read[$k]{dirs} };
  record("area", $k, @$_{qw(dir code file)}, join("\n", @{ $_->{patterns} })) for @{ $read[$k]{areas} };
  record("error", $k, @$_) for @{ $read[$k]{errors} };
  record("ignore", $k, $_->[0], $_->[1] =~ tr/\0//dr) for @{ $read[$k]{ignores} };
}
record("duplicate", $_->[0], join(" and ", @$_[1 .. $#$_])) for Components::duplicates(@{ $read[0]{areas} });
'
perl -e "$REQ_READER$COMPONENTS$PRINT_TABLES" -- "$repo_root" "$scratch/oids" "${trees[@]}" > "$scratch/tables"

# The Areas' rows, and the Component folders of the staged tree, the base, HEAD
# and all of them. The root, "", is in none of the folder sets: an associative
# array can't take an empty key. component_number numbers every folder, the root
# 0. The drift ignore files are HEAD's, not the index's, so a commit can't exempt
# its own files.
area_tree=() area_dir=() area_code=() area_path=() area_patterns=()
declare -A staged_dirs=() base_dirs=() head_dirs=() component_number=([/]=0)
root_ignore=""
ignore_dir=() ignore_patterns=()
table_errors=() base_errors=() duplicates=()
while IFS= read -r -d '' record; do
  case "$record" in
    dir)
      IFS= read -r -d '' k && IFS= read -r -d '' dir
      [ -n "$dir" ] || continue
      component_dirs["$dir"]=1
      [ -n "${component_number["/$dir"]+set}" ] || component_number["/$dir"]="${#component_number[@]}"
      [ "$k" != 0 ] || staged_dirs["$dir"]=1
      [ "$k" != "$base_at" ] || base_dirs["$dir"]=1
      [ "$k" != "$head_at" ] || head_dirs["$dir"]=1
      ;;
    ignore)
      IFS= read -r -d '' k && IFS= read -r -d '' dir && IFS= read -r -d '' patterns
      if [ "$k" != "$head_at" ]; then
        :
      elif [ -z "$dir" ]; then
        root_ignore="$patterns"
      else
        ignore_dir+=("$dir")
        ignore_patterns+=("$patterns")
      fi
      ;;
    area)
      i="${#area_tree[@]}"
      IFS= read -r -d '' "area_tree[i]" && IFS= read -r -d '' "area_dir[i]" &&
        IFS= read -r -d '' "area_code[i]" && IFS= read -r -d '' "area_path[i]" &&
        IFS= read -r -d '' "area_patterns[i]"
      ;;
    error)
      IFS= read -r -d '' k && IFS= read -r -d '' file && IFS= read -r -d '' reason
      [ "$k" != 0 ] || table_errors+=("$file: $reason")
      [ "$k" != "$base_at" ] || base_errors+=("$file: $reason")
      ;;
    duplicate)
      IFS= read -r -d '' code && IFS= read -r -d '' files
      duplicates+=("Area code $code is used in two Area tables ($files)")
      ;;
    *) exit 1 ;;
  esac
done < "$scratch/tables"

[ "${#table_errors[@]}" -eq 0 ] ||
  deny "Drift check can't read a Component's Area table (${table_errors[0]}). Fix that file and stage it again."
[ "${#duplicates[@]}" -eq 0 ] ||
  deny "Drift check: ${duplicates[0]}. Area codes are unique across the repo: give one of the Areas another code in this same commit."

# The requirements folders of the root and every Component.
area_dirs=(docs/requirements/)
for dir in "${!component_dirs[@]}"; do area_dirs+=("${dir}docs/requirements/"); done

# The staged files (against HEAD, or HEAD's parent when amending), sorted into
# area files and source files. A rename counts under both names, so moving a
# source file to an exempt path doesn't drop it from the check.
staged_areas=()
staged_sources=()
while IFS= read -r -d '' path; do
  if is_any_area_file "$path"; then staged_areas+=("$path"); else staged_sources+=("$path"); fi
done < <(git -C "$repo_root" -c core.quotePath=false diff --cached --name-only -z --no-renames "${diff_base[@]+"${diff_base[@]}"}" --)
wait $!

# The test-file patterns live in lib/test-patterns.gitignore, shared with the
# trace check; a missing or unreadable file denies rather than dropping the
# exemption silently.
if ! test_patterns="$(read_test_patterns)"; then
  deny "Drift check can't read its test-file patterns (lib/test-patterns.gitignore in the plugin). Reinstall the plugin."
fi

new_matcher "$scratch"

# Which sources need answering, and which area files answer for them: the staged
# ones, or, when the resolution of a merge was found, only what it wrote. The
# "shall" and trace checks read the staged files either way.
find_resolution
if [ "$resolution_found" -eq 1 ]; then
  subject="this merge's resolution"
  sources=("${resolution_sources[@]+"${resolution_sources[@]}"}")
  answering=("${resolution_areas[@]+"${resolution_areas[@]}"}")
else
  subject="this commit"
  sources=("${staged_sources[@]+"${staged_sources[@]}"}")
  answering=("${staged_areas[@]+"${staged_areas[@]}"}")
fi

if [ "${#staged_areas[@]}" -gt 0 ]; then check_shalls; fi
check_traces
[ "${#sources[@]}" -gt 0 ] || exit 0

# The sources HEAD doesn't have: the ones the commit adds and, finishing a
# merge, those another parent added.
declare -A new_path=()
while IFS= read -r -d '' path; do
  new_path["$path"]=1
done < <(git -C "$repo_root" -c core.quotePath=false diff --cached --name-only -z --no-renames --diff-filter=A "${diff_base[@]+"${diff_base[@]}"}" --)
wait $!
for parent in "${merge_parents[@]+"${merge_parents[@]}"}"; do
  while IFS= read -r -d '' path; do
    new_path["$path"]=1
  done < <(git -C "$repo_root" diff-tree -r -z --name-only --no-renames --diff-filter=A HEAD "$parent")
  wait $!
done

old_sources=()
new_sources=()
for path in "${sources[@]}"; do
  if [ -n "${new_path["$path"]+set}" ]; then new_sources+=("$path"); else old_sources+=("$path"); fi
done

# Whether the rows of the tree at place $1 in trees give any Area source paths.
tree_has_paths() {
  local i
  for i in "${!area_tree[@]}"; do
    [ "${area_tree[i]}" != "$1" ] || [ -z "${area_patterns[i]}" ] || return 0
  done
  return 1
}
# The base's table counts for the sources it has, the staged one for new ones.
use_base=0 use_staged=0
if [ -n "$base_at" ] && [ "${#old_sources[@]}" -gt 0 ]; then use_base=1; fi
if [ "${#new_sources[@]}" -gt 0 ]; then use_staged=1; fi

# Whether a table in use holds an Area's paths.
has_area_paths() {
  { [ "$use_base" -eq 1 ] && tree_has_paths "$base_at"; } || { [ "$use_staged" -eq 1 ] && tree_has_paths 0; }
}

# With no Component and no Area claiming anything, any area file answers for any
# source. A broken Component table at the base can't say that nothing claims it.
[ "${#base_errors[@]}" -gt 0 ] || [ "${#component_dirs[@]}" -gt 0 ] || has_area_paths ||
  [ "${#answering[@]}" -eq 0 ] || exit 0

# The sources the commit takes out of the index (removed), and each rename among
# them (renamed_from, renamed_to), as git's own rename detection pairs them,
# whatever the repo's config says. Finishing a merge, another parent's files
# count too, and only what the resolution wrote.
declare -A removed=() is_source=()
renamed_from=()
renamed_to=()
if has_area_paths; then
  for path in "${sources[@]}"; do is_source["$path"]=1; done
  bases=("${diff_base[@]+"${diff_base[@]}"}")
  [ "${#bases[@]}" -gt 0 ] || bases=("")
  [ "$resolution_found" -eq 0 ] || bases=("" "${merge_parents[@]}")
  for base in "${bases[@]}"; do
    while IFS= read -r -d '' status && IFS= read -r -d '' path; do
      to=""
      [[ "$status" != R* ]] || IFS= read -r -d '' to
      [ -n "${is_source["$path"]+set}" ] || continue
      [ -z "${removed["$path"]+set}" ] || continue
      removed["$path"]=1
      if [ -n "$to" ] && [ -n "${is_source["$to"]+set}" ]; then
        renamed_from+=("$path")
        renamed_to+=("$to")
      fi
    done < <(git -C "$repo_root" diff --cached -M50% -l0 --no-rename-empty --name-status -z --diff-filter=DR ${base:+"$base"} --)
    wait $!
  done
  # The staged table says what's left.
  [ "${#removed[@]}" -eq 0 ] || use_staged=1
fi

# The programs below run after lib/req-reader.pl, which ends on a line of its
# own, and each starts by reading stdin into $text.
READ_STDIN='
binmode STDIN;
binmode STDOUT;
my $text = do { local $/; <STDIN> // "" };
'
# Whether the ID in the first argument heads an active requirement in the area
# file on stdin: exits 0 when it does, 10 when it doesn't, and 11, printing
# "<line>: <reason>", when the file can't be parsed. (10 and 11 can't be
# mistaken for a perl that died, which exits with another code.)
FIND_ACTIVE_REQUIREMENT='
my ($requirements, $error) = ReqReader::requirements($text);
if (defined $error) { print $error; exit 11 }
exit((grep { $_->{id} eq $ARGV[0] && !$_->{retired} } @$requirements) ? 0 : 10);
'

# Whether ID $1 heads an active requirement in the tree at place $2 in trees,
# in the area file that one of that tree's Area tables gives for its code. A
# README or area file that isn't there doesn't hold it, and neither does a
# table row naming anything but an area file, nor an area file that can't be
# parsed: the first such error is left in parse_error, and the tree in
# parse_tree.
has_requirement() {
  local code="${1#req-}" tree="${trees[$2]}" i dir file error status
  code="${code%-*}"
  local -A files=()   # "/<folder>" → the area file its table gives; a later row wins
  for i in "${!area_tree[@]}"; do
    [ "${area_tree[i]}" != "$2" ] || [ "${area_code[i]}" != "$code" ] ||
      files["/${area_dir[i]}"]="${area_path[i]}"
  done
  for dir in "${!files[@]}"; do
    file="${files["$dir"]}"
    dir="${dir#/}"
    is_area_file "${file#"$dir"}" || continue
    git -C "$repo_root" cat-file blob "$tree:$file" > "$scratch/area" 2>/dev/null || continue
    status=0
    error="$(perl -e "$REQ_READER$READ_STDIN$FIND_ACTIVE_REQUIREMENT" -- "$1" < "$scratch/area")" || status=$?
    case "$status" in
      0) return 0 ;;
      10) ;;
      11) [ -n "$parse_error" ] || { parse_error="$file:$error" parse_tree="$tree"; } ;;
      *) exit 1 ;;
    esac
  done
  return 1
}

# Denies a restored trailer naming ID $1, whose lookup met parse_error in
# parse_tree. The line number is that tree's, and how to fix it depends on it:
# a merge takes a fix to the staged files, but no commit ahead of its own.
deny_unparsed() {
  local where advice
  case "$parse_tree" in
    "")
      where="in the staged files"
      advice="Fix that file, stage it with git add, then make this commit."
      ;;
    HEAD)
      where="at HEAD"
      advice="Fix that file, commit the fix, then make this commit."
      [ "${#merge_parents[@]}" -eq 0 ] ||
        advice="Abort the merge (git merge --abort), fix that file, commit the fix, then merge again."
      ;;
    *)
      where="in the merged commit ${parse_tree:0:7}"
      advice="Abort the merge (git merge --abort), fix that file on the branch being merged, commit the fix, then merge again."
      ;;
  esac
  deny "Drift check can't look up $1, which the restored trailer names: its area file $where can't be parsed ($parse_error). $advice"
}

# Drop exempt files: ones that can't change behaviour.
DEFAULT_EXEMPT="# Tests
$test_patterns"'
# Lockfiles
*.lock
package-lock.json
pnpm-lock.yaml
uv.lock
Cargo.lock
go.sum
# Docs (.scratch/ and the docs/ of a Component go by in_record_folder)
*.md
/docs/**
# Plumbing
.gitignore
.gitattributes
.editorconfig
/.github/**
/.claude/**
LICENSE*'

# Prints, NUL-terminated, the sources that match the gitignore patterns in $1.
matching_sources() {
  printf '%s\0' "${sources[@]}" | matching_paths "$scratch" "$1"
}

# The matcher for Component-relative patterns (lib/paths.sh), made on first use.
matcher=""
need_matcher() {
  [ -z "$matcher" ] || return 0
  matcher="$scratch/by-component"
  new_matcher "$matcher"
  mkdir "${component_number[@]/#/$matcher/}"
}
# split_paths <folders> <path>...: writes each path, relative to the folder it
# belongs to among those in the array named <folders>, to that folder's list for
# matching_by_component.
split_paths() {
  local folders="$1" path n fd
  local -n folder_set="$1"
  shift
  need_matcher
  for n in "${component_number[@]}"; do : > "$matcher/paths-$n"; done
  # With no Component, every path is the root's: the whole list in one write.
  if [ "${#folder_set[@]}" -eq 0 ]; then
    [ $# -eq 0 ] || printf '%s\0' "$@" > "$matcher/paths-0"
    return 0
  fi
  local fds=()
  for n in "${component_number[@]}"; do
    exec {fd}> "$matcher/paths-$n"
    fds[n]=$fd
  done
  for path in "$@"; do
    component_of "$path" "$folders"
    printf '%s\0' "${path#"$owner"}" >&"${fds[${component_number["/$owner"]}]}"
  done
  for fd in "${fds[@]}"; do exec {fd}>&-; done
}

declare -A exempt=()
add_exempt() {
  while IFS= read -r -d '' path; do
    exempt["$path"]=1
  done < <(matching_sources "$1")
  wait $!
}
add_exempt "$DEFAULT_EXEMPT"

# Each source goes by the tables that judge its ownership: the base's for a path
# it has, else the staged one.
for path in "${sources[@]}"; do
  folders=base_dirs
  [ -z "${new_path["$path"]+set}" ] || folders=staged_dirs
  ! in_record_folder "$path" "$folders" || exempt["$path"]=1
done

# The repo's own patterns, matched separately so that a negation there can't
# re-include a default: they add to the defaults, never replace them. A
# Component's are relative to it, and see only the files that belong to it.
[ -z "$root_ignore" ] || add_exempt "$root_ignore"
if [ "${#ignore_dir[@]}" -gt 0 ]; then
  job_dir=("${ignore_dir[@]}") job_patterns=("${ignore_patterns[@]}")
  split_paths head_dirs "${sources[@]}"
  matching_by_component "$matcher"
  for job in "${!job_dir[@]}"; do
    while IFS= read -r -d '' path; do
      exempt["${job_dir[job]}$path"]=1
    done < "$matcher/match-$job"
  done
fi

checked_sources=()
for path in "${sources[@]}"; do
  [ -n "${exempt["$path"]+set}" ] || checked_sources+=("$path")
done

# What each Area owns among the checked sources: owner_code, owner_file and
# owner_sources, one entry for each Area and area file.
owner_code=()
owner_file=()
owner_count=()
owner_shown=()
declare -A owner_at=()
declare -A claimed=()   # path → an Area that claims it
# claim <tree> <folders> <path>...: files the paths under the Areas of the tree at
# place <tree> in trees whose patterns match them. An Area claims only among the
# files of its own folder.
claim() {
  local tree="$1" folders="$2" code file i row job path paths=()
  shift 2
  for path in "$@"; do
    [ -n "${exempt["$path"]+set}" ] || paths+=("$path")
  done
  [ "${#paths[@]}" -gt 0 ] || return 0
  job_dir=() job_patterns=()
  local job_row=()
  for row in "${!area_tree[@]}"; do
    [ "${area_tree[row]}" = "$tree" ] && [ -n "${area_patterns[row]}" ] || continue
    job_dir+=("${area_dir[row]}")
    job_patterns+=("${area_patterns[row]}")
    job_row+=("$row")
  done
  [ "${#job_row[@]}" -gt 0 ] || return 0
  split_paths "$folders" "${paths[@]}"
  matching_by_component "$matcher"
  for job in "${!job_row[@]}"; do
    row="${job_row[job]}"
    code="${area_code[row]}" file="${area_path[row]}"
    while IFS= read -r -d '' path; do
      path="${job_dir[job]}$path"
      i="${owner_at["$code $file"]-}"
      if [ -z "$i" ]; then
        i="${#owner_code[@]}"
        owner_at["$code $file"]="$i"
        owner_code[i]="$code" owner_file[i]="$file" owner_count[i]=0 owner_shown[i]=""
      fi
      claimed["$path"]="$code"
      owner_count[i]=$((owner_count[i] + 1))
      case "${owner_count[i]}" in
        1) owner_shown[i]="$path" ;;
        2) owner_shown[i]+=", $path" ;;
      esac
    done < "$matcher/match-$job"
  done
}
# A Component table that can't be read at the base leaves the owner of a file
# there unknown.
if [ "${#base_errors[@]}" -gt 0 ]; then
  for path in "${old_sources[@]+"${old_sources[@]}"}"; do
    [ -n "${exempt["$path"]+set}" ] || {
      where="at HEAD"
      [ "$amend" -eq 0 ] || where="at HEAD's parent"
      deny "Drift check can't read a Component's Area table $where (${base_errors[0]}), so it can't tell which Area owns the files this commit changes. Fix that file, commit the fix on its own, then make this commit."
    }
  done
fi
if [ "$use_base" -eq 1 ]; then claim "$base_at" base_dirs "${old_sources[@]+"${old_sources[@]}"}"; fi
if [ "$use_staged" -eq 1 ]; then claim 0 staged_dirs "${new_sources[@]+"${new_sources[@]}"}"; fi

# Stale paths. No trailer answers for these: only the table does.
stale=""
add_stale() {
  [ -z "$stale" ] || stale+="; "
  stale+="$1"
}
# The READMEs whose tables are behind the stale paths, each once.
stale_readmes=""
declare -A stale_dirs=()
add_stale_readme() {
  [ -z "${stale_dirs["/$1"]+set}" ] || return 0
  stale_dirs["/$1"]=1
  [ -z "$stale_readmes" ] || stale_readmes+=" and "
  stale_readmes+="$1$readme"
}
if [ "${#removed[@]}" -gt 0 ]; then
  # A path the staged table still gives that matched a file the commit removes,
  # and matches none now. One that matched nothing before matches no removed file.
  # Each path is matched with the cell's later `!` patterns, which narrow it.
  job_dir=() job_patterns=()
  job_label=()
  for row in "${!area_tree[@]}"; do
    [ "${area_tree[row]}" = 0 ] && [ -n "${area_patterns[row]}" ] || continue
    mapfile -t cell <<< "${area_patterns[row]}"
    for i in "${!cell[@]}"; do
      pattern="${cell[i]}"
      [[ "$pattern" != '!'* ]] || continue
      narrowed="$pattern"
      for later in "${cell[@]:i+1}"; do
        [[ "$later" != '!'* ]] || narrowed+=$'\n'"$later"
      done
      job_dir+=("${area_dir[row]}")
      job_patterns+=("$narrowed")
      job_label+=("${area_code[row]}'s path $pattern matches no file")
    done
  done
  if [ "${#job_dir[@]}" -gt 0 ]; then
    split_paths staged_dirs "${!removed[@]}"
    matching_by_component "$matcher"
    # Of the paths that matched a removed file, those no file matches now.
    dirs=() patterns=() labels=()
    for job in "${!job_dir[@]}"; do
      [ -s "$matcher/match-$job" ] || continue
      dirs+=("${job_dir[job]}")
      patterns+=("${job_patterns[job]}")
      labels+=("${job_label[job]}")
    done
    if [ "${#dirs[@]}" -gt 0 ]; then
      job_dir=("${dirs[@]}") job_patterns=("${patterns[@]}")
      mapfile -d '' -t index_paths < <(git -C "$repo_root" ls-files -z)
      wait $!
      split_paths staged_dirs "${index_paths[@]+"${index_paths[@]}"}"
      matching_by_component "$matcher"
      for job in "${!job_dir[@]}"; do
        [ -s "$matcher/match-$job" ] || { add_stale "${labels[job]}"; add_stale_readme "${job_dir[job]}"; }
      done
    fi
  fi
fi
moved=0
for i in "${!renamed_from[@]}"; do
  from="${renamed_from[i]}" to="${renamed_to[i]}"
  [ -n "${claimed["$from"]+set}" ] && [ -z "${claimed["$to"]+set}${exempt["$to"]+set}" ] || continue
  moved=$((moved + 1))
  component_of "$from" base_dirs
  add_stale_readme "$owner"
  [ "$moved" -gt 2 ] || add_stale "$from (${claimed["$from"]}) moved to $to, which no Area claims"
done
[ "$moved" -le 2 ] || add_stale "+$((moved - 2)) more moved"
[ -z "$stale" ] ||
  deny "Drift check: $subject leaves Area paths stale: $stale. Update the Paths column of the Area table in $stale_readmes in this same commit: change or drop a path that matches no file, and add a moved file's new path to an Area. No trailer overrides this."

[ "${#checked_sources[@]}" -gt 0 ] || exit 0

# The Areas whose file the commit doesn't change.
declare -A answered_by_file=()
for path in "${answering[@]+"${answering[@]}"}"; do
  answered_by_file["$path"]=1
done
unanswered=()
for i in "${!owner_code[@]}"; do
  [ -n "${answered_by_file["${owner_file[i]}"]+set}" ] || unanswered+=("$i")
done

# The source no Area claims whose own folder has no area file in the commit:
# unmet_dir, unmet_count and unmet_shown, one entry for each such folder.
declare -A answered_folder=() unmet_at=()
for path in "${answering[@]+"${answering[@]}"}"; do
  answered_folder["/${path%docs/requirements/*}"]=1
done
unmet_dir=() unmet_count=() unmet_shown=()
for path in "${checked_sources[@]}"; do
  [ -z "${claimed["$path"]+set}" ] || continue
  folders=base_dirs
  [ -z "${new_path["$path"]+set}" ] || folders=staged_dirs
  component_of "$path" "$folders"
  [ -z "${answered_folder["/$owner"]+set}" ] || continue
  i="${unmet_at["/$owner"]-}"
  if [ -z "$i" ]; then
    i="${#unmet_dir[@]}"
    unmet_at["/$owner"]="$i"
    unmet_dir[i]="$owner" unmet_count[i]=0 unmet_shown[i]=""
  fi
  unmet_count[i]=$((unmet_count[i] + 1))
  case "${unmet_count[i]}" in
    1) unmet_shown[i]="$path" ;;
    2) unmet_shown[i]+=", $path" ;;
  esac
done
if [ "${#unanswered[@]}" -eq 0 ] && [ "${#unmet_dir[@]}" -eq 0 ]; then exit 0; fi

# Whether a trailer answers for the source no Area claims, and for which Areas.
trailed=0
declare -A covered=()
trailer_status=0
trailer_lines="$(printf '%s' "$message" | perl -e "$TRAILER_CHECK" -- "${trailers[@]+"${trailers[@]}"}")" || trailer_status=$?
case "$trailer_status" in
  0) exit 0 ;;
  1) ;;
  2) deny "The Requirements trailer must be in one of the message's closing paragraphs (trailer lines only, with no prose after them) and give a reason of at least three words: \"Requirements: unchanged — <reason>\", or \"Requirements: unchanged (xxx) — <reason>\" for one Area." ;;
  3) deny "The restored trailer must be in one of the message's closing paragraphs (trailer lines only, with no prose after them) and name a Requirement ID: \"Requirements: restored — req-xxx-nnn\"." ;;
  10)
    trailed=1
    # Each ID must head an active (not retired) requirement at HEAD, in the area
    # file HEAD's Area table gives for its code, so a commit can't vouch for a
    # requirement or Area it adds itself. Finishing a merge: at HEAD or another
    # parent, and still in the staged files.
    while read -r kind id; do
      if [ "$kind" = unchanged ]; then covered["$id"]=1; continue; fi
      found=0 parse_error=""
      for base in $head_at "${parents_at[@]+"${parents_at[@]}"}"; do
        if has_requirement "$id" "$base"; then found=1 parse_error=""; break; fi
      done
      if [ "${#merge_parents[@]}" -gt 0 ] && ! has_requirement "$id" 0; then found=0; fi
      [ "$found" -eq 1 ] || [ -z "$parse_error" ] || deny_unparsed "$id"
      [ "$found" -eq 1 ] ||
        deny "The restored trailer names $id, which is not an active requirement in docs/requirements/. Name the requirement the fix restores."
      code="${id#req-}"
      covered["${code%-*}"]=1
    done <<< "$trailer_lines"
    ;;
  *) exit 1 ;;
esac

# An Area still to answer denies the commit. With none, a trailer answers for
# the unclaimed source.
list=""
for i in "${unanswered[@]+"${unanswered[@]}"}"; do
  [ -z "${covered["${owner_code[i]}"]+set}" ] || continue
  [ -z "$list" ] || list+="; "
  list+="${owner_code[i]} (${owner_shown[i]}"
  [ "${owner_count[i]}" -le 2 ] || list+=", +$((owner_count[i] - 2)) more"
  list+=") needs ${owner_file[i]}"
done
[ -z "$list" ] ||
  deny "Drift check: $subject changes source files of Areas that haven't answered: $list. Update the affected requirement in each of those files in this same commit, or, if the Area's observable behaviour doesn't change, end the message with the trailer \"Requirements: unchanged (xxx) — <reason>\", one for each Area (without \"(xxx)\" it covers every Area); if it fixes code to match an existing requirement, \"Requirements: restored — req-xxx-nnn\"."
[ "$trailed" -eq 0 ] || exit 0

missing=""
for i in "${!unmet_dir[@]}"; do
  summary="${unmet_shown[i]}"
  [ "${unmet_count[i]}" -le 2 ] || summary+=", +$((unmet_count[i] - 2)) more"
  if [ -z "$missing" ]; then
    missing="source files ($summary) but no Requirements area file in ${unmet_dir[i]}docs/requirements/"
  else
    missing+=", and source files ($summary) but none in ${unmet_dir[i]}docs/requirements/"
  fi
done

deny "Drift check: $subject changes $missing. Update the affected requirement in this same commit, or, if observable behaviour doesn't change, end the message with the trailer \"Requirements: unchanged — <reason>\"; if it fixes code to match an existing requirement, \"Requirements: restored — req-xxx-nnn\"."
