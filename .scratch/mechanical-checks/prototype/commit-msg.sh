#!/usr/bin/env bash
# PROTOTYPE (mechanical-checks ticket 06), throwaway: not installed by anything.
#
# A git commit-msg hook that runs the plugin's drift check on the commit git is
# about to make, in place of reading the shell command. It feeds
# hooks/drift-check.sh the JSON of a made-up `git commit -F <message file>`.
# It can't pass --amend: git doesn't say the commit is one.

# Only Claude's commits. Yours have no CLAUDECODE and pass untouched.
[ "${CLAUDECODE-}" = 1 ] || exit 0

# Where the plugin is now. An update moves it, and the old folder stays for a
# while, so a path written into this file would go on running the old check.
# STOOPS_ROOT overrides, for try.sh.
root="${STOOPS_ROOT-}"
if [ -z "$root" ]; then
  root="$(claude plugin list --json 2>/dev/null | perl -MJSON::PP -e '
    local $/;
    for (@{ decode_json(<STDIN>) }) {
      next unless $_->{id} eq "stoops-skills\@stoops-skills" && $_->{enabled};
      print $_->{installPath};
      last;
    }')"
  command -v cygpath >/dev/null && [ -n "$root" ] && root="$(cygpath -u "$root")"
fi
[ -f "$root/hooks/drift-check.sh" ] || {
  echo "Drift check: can't find the stoops-skills plugin, so this commit is blocked." >&2
  exit 1
}

# The message file still holds git's comment lines (an editor's help, a merge's
# "# Conflicts:"), which would follow the trailer. git drops them after this
# hook, so the check reads a copy without them. With -m, git keeps a line that
# starts with "#"; this drops it all the same.
message="$(mktemp)"
trap 'rm -f "$message"' EXIT
git stripspace --strip-comments < "$1" > "$message" || exit 1
command -v cygpath >/dev/null && message="$(cygpath -m "$message")"

# git runs the hook at the top of the work tree.
out="$(perl -MJSON::PP -MCwd -e '
  print encode_json({ tool_name => "Bash", cwd => getcwd(),
    tool_input => { command => "git commit -F \x27$ARGV[0]\x27" } })' "$message" |
  bash "$root/hooks/drift-check.sh")" || exit 1
[ -z "$out" ] && exit 0
printf '%s' "$out" | perl -MJSON::PP -e '
  local $/; binmode STDERR, ":utf8";
  print STDERR decode_json(<STDIN>)->{hookSpecificOutput}{permissionDecisionReason}, "\n"' >&2
exit 1
