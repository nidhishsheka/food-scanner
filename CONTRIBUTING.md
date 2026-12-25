# Contributing

Thanks for helping. Bug reports, label photos for the dataset and code are all welcome. The quickest way to report a wrong result is the flag button on the result screen.

## Ground rules

1. **Traceable.** Every number the app shows must come from data, a documented calculation or a cited reference. New thresholds need a source in the relevant spec.
2. **Scoring is deterministic.** Changes to `lib/nutrition/` must keep the 52 Open Food Facts parity cases passing and bump `algorithmVersion` if results change.
3. **AI never decides.** It may only explain the facts sheet (decisions 005, 015).
4. **Pure modules stay pure.** `nutrition/`, `ingredients/`, `insights/`, `compare/` and `ai/` don't import Flutter. `test/architecture_test.dart` checks this.

## Setup

```bash
./scripts/bootstrap.sh       # first time: generates platform folders
flutter run -d chrome        # quickest way to try it
```

Before a pull request:

```bash
dart format lib test scripts
flutter analyze
flutter test
```

CI runs the same checks and builds a debug APK and the web app.

## Where things go

- Rules and references: `docs/*_SPEC.md`. Change the spec in the same pull request as the code.
- Architectural choices: add a numbered entry to `docs/DECISIONS.md`.
- User-visible changes: `CHANGELOG.md`.

## Label photos for the dataset

See `dataset/README.md`. Only photograph packs you bought; don't include people, receipts or anything personal.

## Data licence

Product data from Open Food Facts is under the ODbL. If you add data derived from it, keep the attribution. Code is MIT.
