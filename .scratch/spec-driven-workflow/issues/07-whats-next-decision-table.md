# 07: What's-next decision table

Type: prototype
Status: open
Blocked by: 04

## Question

How should what's-next behave? Prototype a rough decision table: each detectable state (no glossary, grilling just finished, spec with no tickets, open tickets on the frontier, a ticket done with no review, a branch ready for a PR, a repo not yet conformed, …) paired with the skill it recommends and the one-line reason it gives. React to it, to settle:

- Which states it detects from the repo, and which only from the conversation.
- Whether it recommends one next step, or one step plus alternatives.
- How it covers Matt's on-ramps (`/triage`, `/diagnosing-bugs`, `/wayfinder`) as well as the main flow.
