#!/usr/bin/env bash
# Asks the drift check what it would decide for a commit command in a repo, the
# way Claude Code feeds it on PreToolUse. Prints "allow" or the deny reason.
# Stage the files first (git add), then:
#   bash tests/hook-try.sh <repo> 'git commit -m "message"' [Bash|PowerShell]

set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
repo="${1:?usage: hook-try.sh <repo> '<git commit command>' [Bash|PowerShell]}"
cmd="${2:?git commit command}"
tool="${3:-Bash}"

json=$(perl -CA -MJSON::PP -e 'print encode_json({tool_name=>$ARGV[2],cwd=>$ARGV[0],tool_input=>{command=>$ARGV[1]}})' "$repo" "$cmd" "$tool")
out=$(printf '%s' "$json" | bash "$ROOT/hooks/drift-check.sh") || { echo "hook failed (exit $?)"; exit 1; }
if [ -z "$out" ]; then
  echo "allow"
else
  printf '%s\n' "$out" | perl -MJSON::PP -e 'binmode STDOUT, ":utf8"; my $d = decode_json(join "", <STDIN>); print "deny: $d->{hookSpecificOutput}{permissionDecisionReason}\n"'
fi
