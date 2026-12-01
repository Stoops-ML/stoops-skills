# 08: Requirements engineering practice

Type: research
Status: resolved
Blocked by: None

## Question

What do the established requirements-engineering sources prescribe for writing and managing individual requirements, and what lightweight subset suits a repo where agents keep Requirements and code in step?

Compare ISO/IEC/IEEE 29148, EARS (Easy Approach to Requirements Syntax), the INCOSE Guide to Writing Requirements, and Volere on:

- Statement form: "shall" wording, EARS patterns (ubiquitous, event-driven, state-driven, unwanted behaviour, optional feature).
- Per-requirement attributes: ID, rationale, priority, source, verification method, status, FR/NFR typing, and how each source defines them.
- Quality criteria for a single requirement and for a set (e.g. necessary, unambiguous, singular, verifiable, consistent, complete).
- Verification methods (test, inspection, analysis, demonstration).
- Status lifecycles and how retirement and change are handled.
- Traceability: what links each source expects (need → requirement → test) and whether a matrix is expected.
- Whether stakeholder requirements and system requirements are kept as separate layers.

End with a recommended lightweight subset for the default level (agreed in charting: EARS-style statements, ID, rationale, verification method, status), naming anything the sources treat as essential that this subset leaves out.

## Answer

Full findings: branch `research/requirements-engineering-practice` (commit 29e7803), file `.scratch/spec-driven-workflow/research/08-requirements-engineering-practice.md`.

Source gaps: incose.org PDFs returned 403, so INCOSE rests on Jama's summary, SEBoK and arXiv 2410.21288. Paywalled ISO 29148 clauses 5.2.4–5.2.8 rest on summaries (mainly ReqView's template); only clause 3 definitions and the contents list come from the official preview.

Recommended subset: keep the default level (EARS "shall" statement, Requirement ID, rationale, verification method, Requirement status), with these changes:
- Verification carries a pass criterion, e.g. `test: <file> "<case>"` (Volere's fit criterion, INCOSE's success criteria).
- Trace-to-source (the Spec or issue that introduced the requirement) on by default rather than optional: ISO, INCOSE and Volere all treat upward tracing as essential.
- House rules: use glossary terms, and run set-level checks (consistent, no duplicates, unwanted behaviour covered).

Challenges to charting decisions (open for "Requirements file format", 03):
- INCOSE keeps lifecycle status and verification status as separate attributes. The single status list has no state for a verified requirement whose test later fails.
- No source defines our status words or the never-reuse rule for retired IDs; they're house conventions.
- The 2009 EARS paper claims fit mainly for high-level stakeholder requirements, not per-area system behaviour.
