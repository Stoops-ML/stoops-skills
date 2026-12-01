# Verification is derived, not stored

A requirement's status records only its lifecycle (proposed, approved, implemented, retired). Whether it is verified is never written into the Requirements file: it is found by checking the requirement's pass criterion, either by running the test it names or by `/code-review` inspecting it. We dropped the *verified* status from charting, and did not take INCOSE's separate verification-status attribute either, because any stored pass/fail value goes stale the moment code or tests change. That staleness is the drift this plugin exists to prevent.

## Considered Options

- **Single list with *verified*** (proposed → approved → implemented → verified → retired): has no state for a verified requirement whose test later fails, so it quietly claims a test passes when it no longer does.
- **Separate lifecycle and verification attributes** (INCOSE): handles failure, but someone has to keep the verification field current after every test run. That is another field to drift.
