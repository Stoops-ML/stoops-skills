# 08: Requirements engineering practice

Type: research
Status: open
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
