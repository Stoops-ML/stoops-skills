# Run by the drift check (hooks/drift-check.sh) as perl -e.
#
# Prints the PreToolUse deny JSON for the UTF-8 reason in $1.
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
