# nutrition/

**Pure Dart. No Flutter imports** (enforced by `test/architecture_test.dart`).

- Normalisation: units, per 100 g / per serving (Milestone 2)
- Validation: energy cross-check, impossible values (Milestone 2)
- Scoring: versioned algorithm defined in `docs/SCORING_SPEC.md` (Milestone 2)
- Explanation: the scorer returns its contributions, never just a number

Same input + same algorithm version = same output, always.
