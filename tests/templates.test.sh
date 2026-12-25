#!/usr/bin/env bash
# Covers: templates/ skills/*/SKILL.md skills/conform/ skills/whats-next/facts.sh lib/req-check.sh lib/trace-check.sh tests/fixtures/ references/ README.md
# Checks the installed-convention templates and the /conform skill's links to them.
# These are the files conform copies into a user's repo, so a slip here ships to
# every install. Runs under bash with grep and coreutils only.

set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$ROOT/templates"
failed=0

fail() { echo "FAIL - $1"; failed=1; }
ok() { echo "ok   - $1"; }
# The templates may be CRLF in a Windows checkout; match without the carriage return.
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
for w in 'docs/stories/<slug>.md' 'exactly as written' 'Spec: <path>' 'never edit' 'no IDs or status'; do
  echo "$rule2" | grep -q -F "$w" && ok "Stories-copy rule mentions '$w'" || fail "Stories-copy rule must mention '$w'"
done
lines "$section" | grep -E '^4\. ' | grep -q -F 'the stories file for work from a Spec, the ticket otherwise' && ok "rule 4 appends the stories file or the ticket as source" || fail "rule 4 must name the stories file or ticket as the source"
# Rule 7: the resolve commit goes on the ticket's branch before it leaves it, and the
# issue tracker's wayfinding Resolve bullet is not the procedure for every ticket.
rule7="$(lines "$section" | grep -E '^7\. ')"
for w in "on the ticket's branch" 'before the branch is merged or its PR is opened' '**Resolve**' '/wayfinder'; do
  echo "$rule7" | grep -q -F -- "$w" && ok "resolve rule mentions '$w'" || fail "resolve rule must mention '$w'"
done

readme="$T/requirements-readme.md"
lines "$readme" | grep -q -E '^<!-- stoops-skills:format v[0-9]+ -->$' && ok "README has a versioned format marker" || fail "README format marker"
source_attr="$(lines "$readme" | grep -F -- '- **Source**')"
echo "$source_attr" | grep -q -F 'stories file (`docs/stories/<slug>.md`)' && echo "$source_attr" | grep -q -F 'ticket when there was no Spec' && echo "$source_attr" | grep -q -F 'conform (derived from code)' && echo "$source_attr" | grep -q -F 'stay as written' && ok "README describes Source as stories file, then ticket, conform unchanged, old entries kept" || fail "README Source description"
tpl_v="$(lines "$readme" | grep -o -m1 'stoops-skills:format v[0-9]*' | grep -o 'v[0-9]*$')"
skill_v="$(lines "$ROOT/skills/conform/SKILL.md" | grep -o -m1 'Format version: v[0-9]*' | grep -o 'v[0-9]*$')"
fixture_v="$(lines "$ROOT/tests/fixtures/requirements-readme.v1.md" | grep -o -m1 'stoops-skills:format v[0-9]*' | grep -o 'v[0-9]*$')"
[ -n "$tpl_v" ] && [ "$tpl_v" = "$skill_v" ] && ok "SKILL.md progress example version matches the README template ($tpl_v)" || fail "format version: template '$tpl_v', SKILL.md progress example '$skill_v'"
[ "$tpl_v" = v9 ] && ok "format version is v9" || fail "format version is '$tpl_v', want v9"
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
echo "$source_attr" | grep -q -F '`<path> @ <sha>`' && ok "README pins a doc Source to the commit it was read at" || fail 'README Source must give the pinned form `<path> @ <sha>`'
echo "$source_attr" | grep -q -F 'one allowed edit' && echo "$source_attr" | grep -q -F 'appending ` @ <sha>`' && ok "README allows appending a pin as the one edit to an existing Source" || fail 'README Source must allow appending ` @ <sha>` as the one allowed edit'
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
[ "$(echo "$table" | grep -c '')" -eq 2 ] && echo "$table" | head -1 | grep -q '^| Code | Area | File | Scope |$' && ok "README renders a header-only Area table with no Areas" || fail "README with no Area rows must leave a header and separator only"
[ "$(lines "$readme" | grep -A1 -m1 '^|---' | tail -1)" = '{{AREA_ROWS}}' ] && ok "placeholder sits directly under the table separator" || fail "{{AREA_ROWS}} must sit right under the separator row"
lines "$readme" | grep -q -x '## Conventions' && ok "README has ## Conventions" || fail "README ## Conventions"

[ "$(lines "$T/coding-standards-requirements.md" | head -1)" = "## Requirements" ] && ok "CODING_STANDARDS text starts with ## Requirements" || fail "CODING_STANDARDS text heading"
cs="$(lines "$T/coding-standards-requirements.md" | tr '\n' ' ' | tr -s ' ')"
for w in 'test name contains its Requirement ID' 'no "shall"' 'more than one behaviour in one statement' 'a requirement whose `Source:` names a path that does not exist' '`conform (…)`' 'area files the range does not touch'; do
  echo "$cs" | grep -q -F "$w" && ok "CODING_STANDARDS text mentions '$w'" || fail "CODING_STANDARDS text must mention '$w'"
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

adr="$ROOT/skills/conform/adr-pass.md"
grep -q -E '^## 8. ADR pass' "$skill" && grep -q -F 'skills/conform/adr-pass.md' "$skill" && [ -f "$adr" ] && ok "conform step 8 points at an existing adr-pass.md" || fail "step 8 must point at skills/conform/adr-pass.md, which must exist"
for w in 'docs/adr/' 'never create it' 'git mv' 'commit-date order' 'Never edit' 'no `Requirements:` trailer' 'duplicate' 'Open items' 'State: drafted' 'State: reviewed'; do
  grep -q -F "$w" "$adr" && ok "adr-pass.md mentions '$w'" || fail "adr-pass.md must mention '$w'"
done
grep -q -F 'ADR pass' "$rerun" && ok "rerun.md runs the ADR pass" || fail "rerun.md must mention the ADR pass"
grep -q -F 'ADR pass' "$nosrc" && ok "no-source.md runs the ADR pass" || fail "no-source.md must mention the ADR pass"
grep -q -F 'docs/adr/' "$draft" && grep -q -F 'once per Area' "$draft" && ok "draft-area.md reads docs/adr/ once per Area" || fail "draft-area.md must read docs/adr/ once per Area"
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

wn="$ROOT/skills/whats-next/SKILL.md"
grep -q -F 'references/matt-setup.md' "$wn" && ok "whats-next points at the shared setup check" || fail "whats-next must point at references/matt-setup.md"
grep -q -F 'skills/whats-next/facts.sh' "$wn" && [ -f "$ROOT/skills/whats-next/facts.sh" ] && ok "whats-next points at an existing facts.sh" || fail "whats-next must point at skills/whats-next/facts.sh, which must exist"
rows="$(grep -c -E '^\| [1-9][0-9]* \|' "$wn")"
[ "$rows" = 21 ] && ok "whats-next table has rows 1 to 21" || fail "whats-next table has $rows numbered rows, want 21"
# The plain /code-review is Claude Code's built-in skill: given a bare commit it reviews that one
# commit, not the changes since it. Recommendations must name Matt's skill in full, or give
# the built-in a range (`/code-review <base>..HEAD`).
plain_review="$(cd "$ROOT" && git grep -n -E '`/code-review [^`]+`' -- CLAUDE.md README.md skills templates docs/agents references | grep -v -E '`/code-review [^`]*\.\.[^`]*`' || true)"
[ -z "$plain_review" ] && ok "no file recommends the plain /code-review with an argument" || fail "plain /code-review with an argument (use /mattpocock-skills:code-review): $plain_review"
row_of() { lines "$wn" | grep -E '^\| [0-9]+ \|' | grep -F "$1" | head -1 | cut -d' ' -f2; }
retire_row="$(row_of 'retire the legacy requirements docs')"
frontier_row="$(row_of '`frontier` isn')"
[ -n "$retire_row" ] && [ "$retire_row" -gt "$frontier_row" ] && ok "whats-next retires legacy docs only after the frontier" || fail "whats-next: the retire row ($retire_row) must be below the frontier row ($frontier_row)"
lines "$wn" | grep -E '^\| 6 \|' | grep -q -F '`/mattpocock-skills:code-review <base>`' && ok "whats-next row 6 names /mattpocock-skills:code-review" || fail "whats-next row 6 must recommend \`/mattpocock-skills:code-review <base>\`"
row7="$(lines "$wn" | grep -E '^\| 7 \|')"
echo "$row7" | grep -q -E 'Status: resolved`[^|]*, then `/pr` if `remote=yes`, else merge to main' && ok "whats-next row 7 resolves the ticket before /pr or merge" || fail "whats-next row 7 must resolve the ticket on the branch before /pr or merge"
lines "$wn" | grep -F '**Status lines.**' | grep -q -F 'never counts against a range' && ok "whats-next: a resolve-only commit doesn't undo a review" || fail "whats-next must say a commit that only changes Status: lines keeps the review"
for w in 'made only to fix' 'saw the uncommitted work' 'Findings left unfixed' 'adjoining parts' 'or in a fix commit' 'treat the range as unreviewed'; do
  lines "$wn" | grep -q -F "$w" || fail "whats-next's reviewed-range rule must say: $w"
done
lines "$wn" | grep -F 'range each' | grep -q -F 'a built-in `/code-review` of one commit does not count' && ok "whats-next does not count a one-commit built-in review" || fail "whats-next's review fact must say a built-in /code-review of one commit does not count"
readme_rules="$(lines "$ROOT/README.md" | grep -o -E 'walks [0-9]+ rules' | grep -o -E '[0-9]+')"
[ "$readme_rules" = "$rows" ] && ok "README gives the whats-next rule count ($rows)" || fail "README says $readme_rules whats-next rules, the table has $rows"

# README: the guide sections in order, and every skill it names exists.
readme_md="$ROOT/README.md"
want="Install|The flow, idea to ship|The requirements-first step|Conforming an existing repo|Not sure what's next?|The ticket board|Matt's other skills"
got="$(lines "$readme_md" | grep -E '^## ' | sed 's/^## //' | paste -sd'|' -)"
[ "$got" = "$want" ] && ok "README has the guide sections in order" || fail "README sections are '$got', want '$want'"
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
