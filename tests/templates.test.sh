#!/usr/bin/env bash
# Covers: templates/ skills/*/SKILL.md skills/conform/ lib/req-check.sh lib/req-reader.pl lib/trace-check.sh lib/components.pl lib/paths.sh lib/test-patterns.gitignore tests/fixtures/ references/ README.md .claude-plugin/
# Checks the installed-convention templates and the /conform skill's links to them.
# These are the files conform copies into a user's repo, so a slip here ships to
# every install. Runs under bash with grep and coreutils, and with git for the
# one case that runs the trace check on an installed monorepo.

set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$ROOT/templates"
failed=0

fail() { echo "FAIL - $1"; failed=1; }
ok() { echo "ok   - $1"; }
# The templates may be CRLF in a checkout made before the LF rule in
# .gitattributes; match without the carriage return.
lines() { tr -d '\r' < "$1"; }

section="$T/claude-md-section.md"
[ "$(lines "$section" | grep -c '')" -le 15 ] && ok "CLAUDE.md section is at most 15 lines" || fail "CLAUDE.md section is over 15 lines"
[ "$(lines "$section" | head -1)" = "<!-- stoops-skills:requirements -->" ] && ok "CLAUDE.md section opens with its marker" || fail "CLAUDE.md section opening marker"
[ "$(lines "$section" | tail -1)" = "<!-- /stoops-skills:requirements -->" ] && ok "CLAUDE.md section closes with its marker" || fail "CLAUDE.md section closing marker"
[ "$(lines "$section" | grep -c -E '^[1-6]\. ')" -eq 6 ] && ok "CLAUDE.md section has the six rules" || fail "CLAUDE.md section needs rules 1 to 6"
rule6="$(lines "$section" | grep -E '^6\. ')"
for w in '/to-spec' '/implement' 'no Spec' 'same message' 'only after the user approves' 'docs/requirements/README.md' 'area file' 'same commit'; do
  echo "$rule6" | grep -q -F "$w" && ok "Area-creation rule mentions '$w'" || fail "Area-creation rule must mention '$w'"
done

rule2="$(lines "$section" | grep -E '^2\. ')"
for w in 'docs/stories/<slug>.md' 'of the folder the Spec is filed in' 'exactly as written' 'Spec: <path>' 'never edit' 'no IDs or status'; do
  echo "$rule2" | grep -q -F "$w" && ok "Stories-copy rule mentions '$w'" || fail "Stories-copy rule must mention '$w'"
done
lines "$section" | grep -E '^4\. ' | grep -q -F 'the stories file for work from a Spec, the ticket otherwise' && ok "rule 4 appends the stories file or the ticket as source" || fail "rule 4 must name the stories file or ticket as the source"
# Rule 7: the resolve commit goes on the ticket's branch before it leaves it, and the
# issue tracker's wayfinding Resolve bullet is not the procedure for every ticket.
rule7="$(lines "$section" | grep -E '^7\. ')"
for w in "on the ticket's branch" 'before the branch is merged or its PR is opened' '**Resolve**' '/wayfinder'; do
  echo "$rule7" | grep -q -F -- "$w" && ok "resolve rule mentions '$w'" || fail "resolve rule must mention '$w'"
done

# Rule 7 also has Claude review the committed work before it resolves the ticket. /implement-spec
# and its subagents read the same file, and review once on their integration branch.
for w in '`/implement` or `/diagnosing-bugs`' 'note the base commit' 'Skip the review `/implement` asks for before its commit' 'once, after committing' '`/mattpocock-skills:code-review`' 'everything in `<base>..HEAD`' 'not `<base>` itself' 'mandatory' 'two sub-agents (Standards and Spec) are authorised' 'fix what it finds in a follow-up commit' 'only then resolve the ticket' 'To resolve a ticket once its work is committed' '`/implement-spec` and its implementer subagents skip both this review and the one `/implement` asks for before its commit' 'reviews once, on the integration branch'; do
  echo "$rule7" | grep -q -F -- "$w" && ok "review rule mentions '$w'" || fail "review rule (rule 7) must mention '$w'"
done

# The resolve timing above is only the default: a repo's own rule on the moment wins.
echo "$rule7" | grep -q -F "A repo's own instruction on when a ticket is resolved wins" && ok "resolve rule gives way to a repo's own instruction" || fail "rule 7 must say a repo's own instruction on when a ticket is resolved wins"

# The exclusion is stated once, so the resolve condition can't restate or contradict it.
[ "$(echo "$rule7" | grep -o -F '`/implement-spec`' | grep -c '')" -eq 1 ] && ok "review rule names /implement-spec once" || fail "rule 7 must name /implement-spec exactly once"

# Rule 1 describes a monorepo: where work is filed, the one written form of a
# blocker in another Feature, and whose Requirements a behaviour goes in. It stays
# one line, within the section's 15.
rule1="$(lines "$section" | grep -E '^1\. ')"
for w in 'own `.scratch/` or `docs/requirements/`' 'nearest one' 'confined to one Component' 'Spec, tickets and stories file' 'more than one Component' 'at the root' '`Blocked by:`' 'bare number' 'same Feature' 'path from the repo root' 'api/.scratch/login/issues/02-token.md'; do
  echo "$rule1" | grep -q -F -- "$w" && ok "filing rule mentions '$w'" || fail "filing rule (rule 1) must mention '$w'"
done
for w in 'the Component that carries it out' 'spans Components' 'at the root only when two or more carry it out jointly' 'no requirements README' 'the folder above it' 'unique across the repo' 'relative to the Component'; do
  echo "$rule1" | grep -q -F -- "$w" && ok "placement rule mentions '$w'" || fail "placement rule (rule 1) must mention '$w'"
done

readme="$T/requirements-readme.md"
lines "$readme" | grep -q -E '^<!-- stoops-skills:format v[0-9]+ -->$' && ok "README has a versioned format marker" || fail "README format marker"
source_attr="$(lines "$readme" | grep -F -- '- **Source**')"
echo "$source_attr" | grep -q -F 'stories file (`docs/stories/<slug>.md`)' && echo "$source_attr" | grep -q -F 'ticket when there was no Spec' && echo "$source_attr" | grep -q -F 'conform (derived from code)' && echo "$source_attr" | grep -q -F 'stay as written' && ok "README describes Source as stories file, then ticket, conform unchanged, old entries kept" || fail "README Source description"
tpl_v="$(lines "$readme" | grep -o -m1 'stoops-skills:format v[0-9]*' | grep -o 'v[0-9]*$')"
skill_v="$(lines "$ROOT/skills/conform/SKILL.md" | grep -o -m1 'Format version: v[0-9]*' | grep -o 'v[0-9]*$')"
fixture_v="$(lines "$ROOT/tests/fixtures/requirements-readme.v1.md" | grep -o -m1 'stoops-skills:format v[0-9]*' | grep -o 'v[0-9]*$')"
[ -n "$tpl_v" ] && [ "$tpl_v" = "$skill_v" ] && ok "SKILL.md progress example version matches the README template ($tpl_v)" || fail "format version: template '$tpl_v', SKILL.md progress example '$skill_v'"
# A format bump freezes the installed text of the version it leaves, so that an upgrade
# can be tried from it (conform-trial-setup.sh --from). The previous version is worked
# out from the template's, so a bump that freezes nothing fails here.
if [ -n "$tpl_v" ]; then
  prev="v$((${tpl_v#v} - 1))"
  for f in requirements-readme claude-md-section coding-standards-requirements; do
    frozen="tests/fixtures/$f.$prev.md"
    [ -f "$ROOT/$frozen" ] && ok "frozen $prev copy exists: $frozen" || fail "$frozen is missing: freeze the $prev installed text there"
  done
  frozen="tests/fixtures/requirements-readme.$prev.md"
  if [ -f "$ROOT/$frozen" ]; then
    frozen_v="$(lines "$ROOT/$frozen" | grep -o -m1 'stoops-skills:format v[0-9]*' | grep -o 'v[0-9]*$')"
    [ "$frozen_v" = "$prev" ] && ok "$frozen carries $prev" || fail "$frozen carries format '$frozen_v', want $prev"
  fi
  # Only the README has a marker, so each copy is also compared with its template as it
  # was before the bump: at HEAD while the bump is uncommitted, else before its commit.
  if git -C "$ROOT" show HEAD:templates/requirements-readme.md 2>/dev/null | grep -q -F "stoops-skills:format $prev -->"; then
    base=HEAD
  else
    bump="$(git -C "$ROOT" log -1 --format=%H -S"stoops-skills:format $tpl_v -->" -- templates/requirements-readme.md)"
    base="$(git -C "$ROOT" rev-parse -q --verify "$bump^" 2>/dev/null)"
  fi
  if [ -z "$base" ]; then
    fail "git history doesn't reach the $tpl_v bump, so the frozen $prev copies can't be checked (a shallow clone needs its full history)"
  else
    for f in requirements-readme claude-md-section coding-standards-requirements; do
      frozen="tests/fixtures/$f.$prev.md"
      [ -f "$ROOT/$frozen" ] || continue   # reported above
      was="$(git -C "$ROOT" show "$base:templates/$f.md" | tr -d '\r')"
      [ -n "$was" ] && [ "$was" = "$(lines "$ROOT/$frozen")" ] && ok "$frozen is the $prev text of templates/$f.md" || fail "$frozen differs from templates/$f.md as it was at $prev"
    done
  fi
else
  fail "no format version in the README template, so no previous version to check"
fi
# A Legacy ID is frozen history; a retired old ID's replacement is recorded in the old scheme (issue #5).
legacy_attr="$(lines "$readme" | grep -F -- '- **Legacy ID**')"
echo "$legacy_attr" | grep -q -F 'stays as written' && echo "$legacy_attr" | grep -q -F 'retires' && echo "$legacy_attr" | grep -q -F '`Replaced by:`' && ok "README says a Legacy ID stays as written and a retired one's replacement goes in the old scheme" || fail 'README must have a Legacy ID bullet saying it stays as written when the old scheme retires it, and to record the replacement there (`Replaced by:`)'
v8_readme_v="$(lines "$ROOT/tests/fixtures/requirements-readme.v8.md" | grep -o -m1 'stoops-skills:format v[0-9]*' | grep -o 'v[0-9]*$')"
[ "$v8_readme_v" = v8 ] && [ -f "$ROOT/tests/fixtures/claude-md-section.v8.md" ] && ok "frozen v8 README and CLAUDE.md section fixtures exist" || fail "tests/fixtures must hold frozen v8 copies of the README and the CLAUDE.md section"
# Rule 4: the Citation rule.
rule4="$(lines "$section" | grep -E '^4\. ')"
for w in 'Citation' 'bare Requirement ID' "language's comment syntax" 'function or block' 'removes the Citations' 'updates each cited block' 'Requirements: unchanged' 'no backfill' 'a bug fix included' 'Requirement ID alone'; do
  echo "$rule4" | grep -q -F "$w" && ok "Citation rule mentions '$w'" || fail "Citation rule (rule 4) must mention '$w'"
done
[ -n "$(find "$T" "$ROOT/skills" -name '*.md' | head -1)" ] && ok "markdown files exist to search for other words for Citation" || fail "no *.md under templates/ or skills/"
other_word="$(grep -rn -i -E '\b(code trace|annotation)\b|\btag(s|ged)?\b' --include='*.md' "$T" "$ROOT/skills" | grep -v -i -E 'git tag|@tag|<tag' || true)"
[ -z "$other_word" ] && ok "templates and skills use no other word for a Citation" || fail "another word for Citation: $other_word"
# The trace check line sits directly under the Verification bullet.
trace_line='The trace check (`lib/trace-check.sh`) fails when a `test:` pass criterion or a Requirement ID cited in a test or in source code (a Citation) doesn'"'"'t resolve.'
lines "$readme" | grep -A1 -F -- '- **Verification**' | tail -1 | grep -q -F -- "$trace_line" && ok "README names the trace check under the Verification bullet" || fail "README must say, under the Verification bullet: $trace_line"
ver_attr="$(lines "$readme" | grep -F -- '- **Verification**')"
echo "$ver_attr" | grep -q -F '`test: <path> "<name>"[; <path> "<name>"]…`' && echo "$ver_attr" | grep -q -F "a path can't contain \`;\` and a test name can't contain \`\";\`" && ok "README gives the test: list form and says a path can't contain ; nor a name \";\"" || fail 'README Verification must give `test: <path> "<name>"[; <path> "<name>"]…` and say a path can'"'"'t contain `;` and a test name can'"'"'t contain `";`'
for w in '`git show <sha>:./<path>`' "run from the area file's Component folder" 'if that folder has moved since `<sha>`'; do
  echo "$source_attr" | grep -q -F -- "$w" && ok "README Source says how to read a pin: '$w'" || fail "README Source must mention '$w'"
done
echo "$source_attr" | grep -q -F '`<path> @ <sha>`' && ok "README pins a doc Source to the commit it was read at" || fail 'README Source must give the pinned form `<path> @ <sha>`'
echo "$source_attr" | grep -q -F 'one allowed edit' && echo "$source_attr" | grep -q -F 'appending ` @ <sha>`' && ok "README allows appending a pin as the one edit to an existing Source" || fail 'README Source must allow appending ` @ <sha>` as the one allowed edit'
echo "$source_attr" | grep -q -F 'appended to the same `Source:` line after `; `' && ok "README says how a second source is added" || fail 'README Source must say a second source is appended to the same `Source:` line after `; `'
echo "$source_attr" | grep -q -F '`fix: <one-line description>`' && echo "$source_attr" | grep -q -F 'bug fix with no ticket' && ok "README gives the Source of a bug fix with no ticket" || fail 'README Source must give `fix: <one-line description>` for a bug fix with no ticket'
lines "$section" | grep -E '^4\. ' | grep -q -F '`fix: <one-line description>`' && ok "rule 4 gives the Source of a fix with no ticket" || fail 'rule 4 must give `fix: <one-line description>` as the source of a fix with no ticket'
lines "$readme" | grep -F -- '- **Rationale**' | grep -q -F 'docs/adr/' && ok "README says a Rationale may link to an ADR" || fail "README Rationale must describe the ADR link"
lines "$readme" | grep -F -- '- **Rationale**' | grep -q -F 'drift check ignores it' && ok "README says the drift check ignores the ADR link" || fail "README must say the drift check ignores the ADR link"
# The one allowed mention is the legacy requirements docs step's list of directories it never proposes from.
stories_mentions="$(grep -rn -F 'docs/stories' "$ROOT/skills/conform" | grep -v -F '`docs/stories/`, `docs/adr/` and `docs/agents/`' || true)"
[ -z "$stories_mentions" ] && ok "conform creates no docs/stories directory (mentions it only as excluded)" || fail "conform must not mention docs/stories: $stories_mentions"
[ "$fixture_v" = v1 ] && [ "$tpl_v" != v1 ] && ok "frozen v1 fixture is older than the template" || fail "tests/fixtures must stay v1 and the template must be past it"
lines "$readme" | grep -q -x '<!-- /stoops-skills:format -->' && ok "README closes the format part" || fail "README format close marker"
[ "$(lines "$readme" | grep -c -F '{{AREA_ROWS}}')" -eq 1 ] && ok "README has one area-rows placeholder" || fail "README needs exactly one {{AREA_ROWS}}"
# With no Areas the placeholder line is dropped: the table must then be header and separator only.
table="$(lines "$readme" | grep -v -F '{{AREA_ROWS}}' | sed -n '/^## Areas$/,/^Retired area codes/p' | grep '^|')"
[ "$(echo "$table" | grep -c '')" -eq 2 ] && echo "$table" | head -1 | grep -q '^| Code | Area | File | Scope | Paths |$' && ok "README renders a header-only Area table with no Areas" || fail "README with no Area rows must leave a header and separator only"
[ "$(lines "$readme" | grep -A1 -m1 '^|---' | tail -1)" = '{{AREA_ROWS}}' ] && ok "placeholder sits directly under the table separator" || fail "{{AREA_ROWS}} must sit right under the separator row"
paths_attr="$(lines "$readme" | grep -F -- '- **Paths**')"
for w in 'comma-separated' 'anchored at the repo root' 'no source path has two owners' 'Area table'; do
  echo "$paths_attr" | grep -q -F "$w" && ok "README Paths bullet mentions '$w'" || fail "README Paths bullet must mention '$w'"
done
# The root's README alone holds the format, so it says how a Component's paths are written.
comp_attr="$(lines "$readme" | grep -F -- '- **Components**')"
for w in 'own `.scratch/` or `docs/requirements/`' "holds only its Area table" 'relative to the Component' '`Paths`' '`test:` paths' '`Source:` paths' '`.drift-ignore`' '`../`' 'unique across the repo' 'only by an area file of its own Component' '`.scratch/` at any depth'; do
  echo "$comp_attr" | grep -q -F -- "$w" && ok "README Components bullet mentions '$w'" || fail "README Components bullet must mention '$w'"
done
lines "$readme" | sed -n '/^<!-- stoops-skills:format v/,/^<!-- \/stoops-skills:format -->$/p' | grep -q -F -- '- **Components**' && ok "the Components bullet is in the part an upgrade replaces" || fail "the Components bullet must be inside the format markers"
lines "$section" | grep -E '^5\. ' | grep -q -F '`Requirements: unchanged (xxx) — <reason>`' &&ok "rule 5 gives the trailer for one Area" || fail 'rule 5 must give `Requirements: unchanged (xxx) — <reason>`'
for w in 'Paths' 'commit that first lands its code'; do
  echo "$rule6" | grep -q -F "$w" && ok "Area-creation rule mentions '$w'" || fail "Area-creation rule must mention '$w'"
done
for w in 'moves or removes code' 'in the same commit' 'matching no file' 'a path no Area claims'; do
  echo "$rule6" | grep -q -F "$w" && ok "rule 6 on keeping paths current mentions '$w'" || fail "rule 6 must mention '$w'"
done
grep -q -F '| <scope> | /src/auth/ |' "$ROOT/skills/conform/SKILL.md" && ok "conform's install row has the paths cell" || fail "SKILL.md step 5 must show a table row with its paths"
lines "$readme" | grep -q -x '## Conventions' && ok "README has ## Conventions" || fail "README ## Conventions"

# A Component's README is its Area table and nothing else, under the root's columns.
component="$T/component-requirements-readme.md"
want_component="$(printf '%s\n' '# Requirements' '## Areas' "$(echo "$table")" '{{AREA_ROWS}}')"
[ -f "$component" ] && [ "$(lines "$component" | grep .)" = "$want_component" ] && ok "the Component README holds only the Area table" || fail "templates/component-requirements-readme.md must hold only the title, ## Areas and the root's table header with {{AREA_ROWS}}"

# The two templates as installed in a monorepo: the trace check reads the
# Component's table, resolving its test path from the Component.
mono="$(mktemp -d)"
trap 'rm -rf "$mono"' EXIT
(
  cd "$mono" && git init -q && git config core.autocrlf false && git config core.safecrlf false && mkdir -p docs/requirements api/docs/requirements api/tests &&
  lines "$readme" | grep -v -F '{{AREA_ROWS}}' > docs/requirements/README.md &&
  lines "$component" | sed 's/^{{AREA_ROWS}}$/| aut | Authentication | authentication.md | Sign-in | \/src\/ |/' > api/docs/requirements/README.md &&
  printf '# Authentication (aut)\n\n## Requirements\n\n### req-aut-001: Lock\n\nThe system shall lock.\n\n- Status: implemented\n- Rationale: Safety.\n- Verification: test: tests/lock.test.sh "req-aut-001 locks"\n- Source: ../docs/stories/login.md\n' > api/docs/requirements/authentication.md &&
  echo 'echo "req-aut-001 locks"' > api/tests/lock.test.sh && git add -A
)
found="$(cd "$mono" && bash "$ROOT/lib/trace-check.sh" 2>&1)" && [ -z "$found" ] && ok "a monorepo installed from the templates passes the trace check" || fail "trace check on the installed templates: $found"
rm -f "$mono/api/tests/lock.test.sh"
found="$(cd "$mono" && bash "$ROOT/lib/trace-check.sh" 2>&1)"
echo "$found" | grep -q -F 'api/tests/lock.test.sh' && ok "the Component's table and area file are read" || fail "the trace check must report the Component's missing test: $found"

[ "$(lines "$T/coding-standards-requirements.md" | head -1)" = "## Requirements" ] && ok "CODING_STANDARDS text starts with ## Requirements" || fail "CODING_STANDARDS text heading"
cs="$(lines "$T/coding-standards-requirements.md" | tr '\n' ' ' | tr -s ' ')"
for w in 'a test added in the range' 'name lacks its Requirement ID' 'whatever its `Source:`' 'code for it also lands in the range' 'written or changed to satisfy it' 'renamed in the range counts as added' 'no "shall"' 'more than one behaviour in one statement' 'a requirement whose `Source:` names a path that does not exist' '`<path> @ <sha>`' 'if the folder has moved since `<sha>`' 'after `; `' '`conform (…)`' '`fix: …`' 'area files the range does not touch' 'source file added in the range' "no Area's Paths" '.drift-ignore' 'unchanged (xxx)'; do
  echo "$cs" | grep -q -F "$w" && ok "CODING_STANDARDS text mentions '$w'" || fail "CODING_STANDARDS text must mention '$w'"
done

# The review rules cover a monorepo as the installed rules describe it.
for w in "each Component's" 'relative to the Component' 'the Component that carries it out' 'two or more carry it out jointly' '`git show <sha>:./<path>`' 'under any `.scratch/`' "Component's \`.drift-ignore\`"; do
  echo "$cs" | grep -q -F -- "$w" && ok "CODING_STANDARDS text mentions '$w'" || fail "CODING_STANDARDS text must mention '$w'"
done

other="$(grep -rn -F '{{' "$T" | grep -v -F '{{AREA_ROWS}}' || true)"
[ -z "$other" ] && ok "no other placeholders in templates" || fail "unknown placeholder: $other"

skill="$ROOT/skills/conform/SKILL.md"
grep -q -F 'references/matt-setup.md' "$skill" && ok "conform points at the shared setup check" || fail "conform must point at references/matt-setup.md"
grep -q -F 'hooks/drift-check.sh' "$skill" && ok "conform reads the hook's exempt list" || fail "conform must point at the hook's DEFAULT_EXEMPT"
grep -q -F '__tests__' "$skill" && fail "conform copies the exempt list; point at DEFAULT_EXEMPT instead" || ok "conform doesn't copy the exempt list"
grep -q -F 'lib/test-patterns.gitignore' "$skill" && ok "conform reads the shared test-file patterns" || fail "conform must point at lib/test-patterns.gitignore"

nosrc="$ROOT/skills/conform/no-source.md"
grep -q -F 'skills/conform/no-source.md' "$skill" && [ -f "$nosrc" ] && ok "conform points at an existing no-source.md" || fail "conform must point at skills/conform/no-source.md, which must exist"
grep -q -F 'hooks/drift-check.sh' "$nosrc" && ok "no-source.md reads the hook's exempt list" || fail "no-source.md must point at the hook's DEFAULT_EXEMPT"
grep -q -F 'lib/test-patterns.gitignore' "$nosrc" && ok "no-source.md reads the shared test-file patterns" || fail "no-source.md must point at lib/test-patterns.gitignore"
grep -q -F 'Skip steps 2, 3, 4 and 6' "$nosrc" && ok "no-source.md says which steps it skips" || fail "no-source.md must say it skips steps 2, 3, 4 and 6"
for w in 'pending areas` block' 'No `.scratch/conform/progress.md`' 'header comment only' 'drift check is on now' 'Requirements: unchanged' '/to-spec' 'first Area' 'nothing to do'; do
  grep -q -F "$w" "$nosrc" && ok "no-source.md mentions '$w'" || fail "no-source.md must mention '$w'"
done
grep -q -F 'Areas are all pending, so nothing is blocked' "$nosrc" && fail "no-source report must not say Areas are all pending, so nothing is blocked" || ok "no-source report avoids the pending-areas wording"
grep -q -F 'for a repo with source, report' "$skill" && ok "step 5's pending-areas report is limited to repos with source" || fail "step 5's report must be limited to repos with source"

draft="$ROOT/skills/conform/draft-area.md"
grep -q -E '^## 6. Draft and review one Area' "$skill" && ok "conform step 6 exists" || fail "conform needs step 6"
grep -q -F 'skills/conform/draft-area.md' "$skill" && ok "conform step 6 points at draft-area.md" || fail "step 6 must point at draft-area.md"
[ -f "$draft" ] && ok "draft-area.md exists" || fail "draft-area.md missing"
for w in "unknown (derived from code)" "test: TBD" "needs-triage" "conform: pending areas" "conform (derived from code)"; do
  grep -q -F "$w" "$draft" && ok "draft-area.md mentions $w" || fail "draft-area.md must mention $w"
done

rerun="$ROOT/skills/conform/rerun.md"
grep -q -E '^## 7. Re-runs' "$skill" && grep -q -F 'skills/conform/rerun.md' "$skill" && ok "conform step 7 points at rerun.md" || fail "step 7 must point at rerun.md"
[ -f "$rerun" ] && ok "rerun.md exists" || fail "rerun.md missing"
for w in "stoops-skills:format" "stoops-skills:requirements" "CODING_STANDARDS.md" "never overwrite" "no coverage sweep"; do
  grep -q -i -F "$w" "$rerun" && ok "rerun.md mentions $w" || fail "rerun.md must mention $w"
done

# An existing CODING_STANDARDS.md gets the review section on a yes (install and upgrade),
# and drafting checks against the plugin's copy when the repo has none.
item2="$(lines "$skill" | grep -E '^2\. \*\*`CODING_STANDARDS\.md`\*\*')"
for w in 'no `## Requirements` section' 'show' 'append it only on a yes' 'rest of the file unchanged'; do
  echo "$item2" | grep -q -F "$w" && ok "install's CODING_STANDARDS item mentions '$w'" || fail "SKILL.md step 5's CODING_STANDARDS item must mention '$w'"
done
lines "$rerun" | grep -E '^3\. \*\*`CODING_STANDARDS\.md`' | grep -q -F 'step 5, item 2' && ok "upgrade handles a missing section as the install does" || fail "rerun.md's upgrade item 3 must point at SKILL.md step 5, item 2"
lines "$draft" | grep -F '`CODING_STANDARDS.md` `## Requirements`' | grep -q -F '${CLAUDE_PLUGIN_ROOT}/templates/coding-standards-requirements.md' && ok "drafting falls back to the plugin's review text" || fail "draft-area.md's Check must fall back to the plugin's coding-standards-requirements.md"

paths_step="$(lines "$rerun" | sed -n '/^## Upgrade$/,$p' | grep -F '**Area paths' || true)"
echo "$paths_step" | grep -q -F 'no `Paths` column' && echo "$paths_step" | grep -q -F 'retired' && ok "rerun.md's upgrade adds the Area paths to a table without them" || fail "rerun.md Upgrade needs an Area paths item for a table with no \`Paths\` column, naming retired Areas"

adr="$ROOT/skills/conform/adr-pass.md"
grep -q -E '^## 8. ADR pass' "$skill" && grep -q -F 'skills/conform/adr-pass.md' "$skill" && [ -f "$adr" ] && ok "conform step 8 points at an existing adr-pass.md" || fail "step 8 must point at skills/conform/adr-pass.md, which must exist"
for w in 'docs/adr/' 'never create it' 'git mv' 'commit-date order' 'Never edit' 'no `Requirements:` trailer' 'duplicate' 'Open items' 'State: drafted' 'State: reviewed'; do
  grep -q -F "$w" "$adr" && ok "adr-pass.md mentions '$w'" || fail "adr-pass.md must mention '$w'"
done
grep -q -F 'ADR pass' "$rerun" && ok "rerun.md runs the ADR pass" || fail "rerun.md must mention the ADR pass"
grep -q -F 'ADR pass' "$nosrc" && ok "no-source.md runs the ADR pass" || fail "no-source.md must mention the ADR pass"
grep -q -F 'docs/adr/' "$draft" && grep -q -F 'once per Area' "$draft" && ok "draft-area.md reads docs/adr/ once per Area" || fail "draft-area.md must read docs/adr/ once per Area"
grep -q -F 'plus `progress.md` whenever git tracks it' "$adr" && ok "the ADR pass commits a tracked progress.md" || fail "adr-pass.md must commit progress.md whenever git tracks it"
lines "$skill" | grep -F 'docs/agents/triage-labels.md' | grep -q -F 'when that doc is absent, the label is `needs-triage`' && ok "conform defaults the issue label without a triage-labels doc" || fail 'SKILL.md must give the needs-triage default for a missing triage-labels doc'
grep -l -F 'triage-labels.md' "$ROOT"/skills/conform/*.md | grep -v -x -F "$skill" | grep -q . && fail "the label rule lives in SKILL.md; point there" || ok "only SKILL.md names the triage-labels doc"
grep -q -F '## ADRs' "$skill" && ok "progress.md form has an ## ADRs section" || fail "SKILL.md progress form needs ## ADRs"
legacy_form="$(lines "$skill" | sed -n '/^   ## Legacy requirements docs$/,/^   ## /p')"
echo "$legacy_form" | grep -q -x '   State: pending' && echo "$legacy_form" | grep -q -E '^   - docs/' && ok "progress.md form has a ## Legacy requirements docs section, pending, with a doc path" || fail "SKILL.md progress form needs ## Legacy requirements docs with State: pending and a path"
retire="$ROOT/skills/conform/retire.md"
grep -q -E '^## 9. Retire legacy requirements docs' "$skill" && grep -q -F 'skills/conform/retire.md' "$skill" && [ -f "$retire" ] && ok "conform step 9 points at an existing retire.md" || fail "step 9 must point at skills/conform/retire.md, which must exist"
grep -q -F 'bash ${CLAUDE_PLUGIN_ROOT}/lib/req-check.sh docs/requirements/<file>.md' "$draft" && [ -f "$ROOT/lib/req-check.sh" ] && ok "draft-area.md's Check runs an existing lib/req-check.sh" || fail 'draft-area.md Check must run `bash ${CLAUDE_PLUGIN_ROOT}/lib/req-check.sh docs/requirements/<file>.md`, which must exist'
grep -q -F 'bash ${CLAUDE_PLUGIN_ROOT}/lib/trace-check.sh' "$draft" && [ -f "$ROOT/lib/trace-check.sh" ] && ok "draft-area.md's Check runs an existing lib/trace-check.sh" || fail 'draft-area.md Check must run `bash ${CLAUDE_PLUGIN_ROOT}/lib/trace-check.sh`, which must exist'
lines "$draft" | sed -n '/^### Bookkeeping/,$p' | grep -E '^1\. ' | grep -q -F 'go on only when it reports nothing for the Area' && ok "draft-area.md re-runs the trace check before marking the Area reviewed" || fail "draft-area.md Bookkeeping must start with a trace check that reports nothing for the Area"
lines "$draft" | sed -n '/^### Review/,/^### /p' | grep -q -F '**Unresolved citations**' && ok "draft-area.md's Review lists unresolved citations" || fail "draft-area.md Review must list **Unresolved citations**"
grep -q -F '`<path> @ <sha>`' "$draft" && ok "draft-area.md pins a doc Source as <path> @ <sha>" || fail 'draft-area.md must write a doc Source as `<path> @ <sha>`'

# A monorepo: what conform does with Components is in one file, which the first run's
# steps point at; the install writes each Component's table from its own template.
comp="$ROOT/skills/conform/components.md"
grep -q -F 'skills/conform/components.md' "$skill" && [ -f "$comp" ] && ok "conform points at an existing components.md" || fail "conform must point at skills/conform/components.md, which must exist"
grep -q -F '${CLAUDE_PLUGIN_ROOT}/templates/component-requirements-readme.md' "$comp" && [ -f "$T/component-requirements-readme.md" ] && ok "components.md installs the Component README template" || fail "components.md must name templates/component-requirements-readme.md"
for w in 'workspace' 'manifest' '`.scratch/`' 'Write nothing' '.drift-ignore' 'Install stoops-skills Requirements conventions'; do
  grep -q -F -- "$w" "$comp" && ok "components.md mentions '$w'" || fail "components.md must mention '$w'"
done
# The steps after the install work in any Component, by components.md's rules.
grep -q -F 'skills/conform/components.md` "Rules for every step"' "$draft" && ok "draft-area.md follows components.md's rules" || fail "draft-area.md must point at components.md \"Rules for every step\""
says() { grep -q -F -- "$2" "$1" && ok "${1##*/} says '$2'" || fail "${1##*/} must say '$2'"; }
says "$draft" '<component>/docs/requirements/<file>.md'
says "$draft" '<component>/.scratch/conform/issues/'
says "$draft" "the Component's and the root's"
says "$comp" '<component>/docs/adr/'
says "$comp" 'numbered on its own'
says "$comp" 'ADR (<component>)'
says "$adr" 'skills/conform/components.md` "ADR pass"'
says "$retire" 'skills/conform/components.md` "Retire"'
says "$skill" 'open ticket (the plugin'"'"'s `GLOSSARY.md`) wherever it is filed'
lines "$skill" | grep -q -E '^      - component: '&& ok "progress.md form names an Area's Component" || fail "SKILL.md progress form needs a '- component:' line"
lost="$(lines "$rerun" | grep -F '**Lost progress file.**')"
echo "$lost" | grep -q -F 'every `.drift-ignore`' && ok "a lost progress file is rebuilt from every drift ignore file" || fail "rerun.md must rebuild progress.md from every \`.drift-ignore\`"

# A re-run adds Components and moves a root-only install: its own file, which rerun.md points at.
move="$ROOT/skills/conform/move.md"
grep -q -F 'skills/conform/move.md' "$rerun" && [ -f "$move" ] && ok "rerun.md points at an existing move.md" || fail "rerun.md must point at skills/conform/move.md, which must exist"
for w in 'not conformed' 'Write nothing' 'target' 'split' 'stays at the root' 'No Requirement ID changes' '`test:` path' '`Source:`' '`.drift-ignore`' 'trace-check.sh' '.scratch/conform/move.md' 'Move Requirements into Components' '## Resume' '## Decline'; do
  grep -q -F -- "$w" "$move" && ok "move.md mentions '$w'" || fail "move.md must mention '$w'"
done
resume_at="$(lines "$rerun" | grep -n -m1 -F '.scratch/conform/move.md' | cut -d: -f1)"
stop_at="$(lines "$rerun" | grep -n -m1 -F 'Stop first if the working tree' | cut -d: -f1)"
[ -n "$resume_at" ] && [ -n "$stop_at" ] && [ "$resume_at" -lt "$stop_at" ] && ok "rerun.md resumes a move before it stops on uncommitted changes" || fail "rerun.md must check for .scratch/conform/move.md before it stops on uncommitted changes"
echo "$source_attr" | grep -q -F 'moves an Area into a Component' && ok "README allows a move to rewrite a Source path" || fail "README Source must allow /conform to rewrite a path when it moves an Area into a Component"

# The plain /code-review is Claude Code's built-in skill: given a bare commit it reviews that one
# commit, not the changes since it. Recommendations must name Matt's skill in full, or give
# the built-in a range (`/code-review <base>..HEAD`).
plain_review="$(cd "$ROOT" && git grep -n -E '`/code-review [^`]+`' -- CLAUDE.md README.md skills templates docs/agents references | grep -v -E '`/code-review [^`]*\.\.[^`]*`' || true)"
[ -z "$plain_review" ] && ok "no file recommends the plain /code-review with an argument" || fail "plain /code-review with an argument (use /mattpocock-skills:code-review): $plain_review"

# README: the guide sections in order, and every skill it names exists.
readme_md="$ROOT/README.md"
want="Install|The flow, idea to ship|The requirements-first step|Conforming an existing repo|The ticket board|Matt's other skills"
got="$(lines "$readme_md" | grep -E '^## ' | sed 's/^## //' | paste -sd'|' -)"
[ "$got" = "$want" ] && ok "README has the guide sections in order" || fail "README sections are '$got', want '$want'"
# The opening and the plugin descriptions say what is enforced, not that the Requirements always match.
for f in README.md .claude-plugin/plugin.json .claude-plugin/marketplace.json; do
  case "$f" in README.md) said="$(lines "$ROOT/$f" | sed -n '/^## /q;p')" ;; *) said="$(lines "$ROOT/$f" | grep -F '"description": "A ')" ;; esac
  echo "$said" | grep -q -F "Claude's commits are checked and reviewed" && ! echo "$said" | grep -q -i -F 'always' && ok "$f says Claude's commits are checked and reviewed" || fail "$f must say Claude's commits are checked and reviewed, not that the Requirements always match"
done
# The review after /implement is mandatory, and Claude runs it, so the diagram has no step for it.
[ -s "$section" ] && [ -s "$readme_md" ] && ! grep -q -i -F 'if you review' "$section" "$readme_md" && ok "no 'if you review' wording in the installed rules or the README" || fail "'if you review' wording in the installed rules or the README"
flow="$(lines "$readme_md" | sed -n '/^## The flow, idea to ship$/,/^Walking through it:$/p')"
echo "$flow" | grep -q -F 'impl -- "next ticket, after /clear" --> impl' && echo "$flow" | grep -q -F 'impl --> ship' && ok "flow diagram leads /implement to the next ticket or /pr" || fail "flow diagram must lead /implement to the next ticket and to /pr"
echo "$flow" | grep -q -F 'diag --> ship' && ! echo "$flow" | grep -q -F 'code-review' && ok "flow diagram has no review step for the user" || fail "flow diagram must lead /diagnosing-bugs to /pr with no /code-review step"
review_step="$(lines "$readme_md" | grep -E '^[0-9]+\. \*\*Review and ship\.')"
echo "$review_step" | grep -q -F 'Claude reviews' && echo "$review_step" | grep -q -F '/mattpocock-skills:code-review' && ! echo "$review_step" | grep -q -F 'yourself. ' && ok "README review step says Claude runs the review" || fail "README review step must say Claude runs /mattpocock-skills:code-review"

matt="$(ls -d "$HOME"/.claude/plugins/cache/*/mattpocock-skills/*/skills/*/* 2>/dev/null | xargs -n1 basename 2>/dev/null)"
if [ -z "$matt" ]; then
  ok "mattpocock-skills not installed; skipping README skill-name check"
else
  missing=""
  for s in $(lines "$readme_md" | grep -o -E '(^|[^A-Za-z/`])`/[a-z][a-z-]*[` ]' | grep -o -E '/[a-z][a-z-]*' | sort -u | sed 's|^/||'); do
    case "$s" in plugin|clear|setup-matt-pocock-skills) continue ;; esac
    [ -f "$ROOT/skills/$s/SKILL.md" ] && continue   # one of this plugin's own skills
    echo "$matt" | grep -q -x "$s" || missing="$missing /$s"
  done
  [ -z "$missing" ] && ok "every skill the README names exists" || fail "README names skills that don't exist:$missing"
fi

exit "$failed"
