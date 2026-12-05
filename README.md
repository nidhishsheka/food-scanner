# Food Scanner *(working name)*

Scan a packaged food product. See what's in it, how it scores, and **why**.

Built India-first: most Indian packaged foods aren't in any open database yet, so photographing the label is a core feature, not a fallback.

> **Status:** Milestone 0 — project setup. Nothing usable yet. See [Roadmap](#roadmap).

## Principles

1. **Traceable.** Every number, score, warning and recommendation shown to the user can be traced to its underlying data, calculation or evidence.
2. **Honest.** "Couldn't verify this product" beats a confident score built on missing data. Incomplete data gives a grade range, not a single grade.
3. **Deterministic scoring.** The score comes from a documented, versioned algorithm ([SCORING_SPEC](docs/SCORING_SPEC.md)). AI may explain results; it never produces them.
4. **Works without extras.** Fully usable without an account, a paid API, an LLM, or (for manually entered labels) an internet connection.
5. **Useful over impressive.** Each technical component earns its place by making the app more useful.

## Roadmap

| # | Milestone | Outcome |
|---|---|---|
| 0 | Setup | Repo, structure, CI |
| 1 | Groundwork | Real-product test dataset + scoring, schema, validation and architecture specs |
| 2 | First end-to-end version | Barcode → Open Food Facts → explained grade, offline history |
| 3 | **Label-photo fallback (MVP)** | Photograph → extract → user verifies → graded |
| 4 | Food intelligence | Ingredients, additives, allergens, merits and demerits, polished UI |
| 5 | Comparison | Side-by-side, alternatives, opt-in contributions to Open Food Facts |
| 6 | Optional AI and release | Plain-language explanations, docs, public release |

## Project layout

```
lib/
  acquisition/   barcode, Open Food Facts, label OCR, manual entry
  nutrition/     normalisation, validation, scoring, explanation   (pure Dart)
  ingredients/   ingredient parsing, additives, allergens          (pure Dart)
  compare/       comparison and alternatives                       (pure Dart)
  data/          local SQLite storage
  ui/            screens and widgets
docs/            specs and decision records
dataset/         real-product test dataset (ground truth)
```

Pure-Dart modules may not import Flutter. `test/architecture_test.dart` enforces this.

## Getting started

Requires the [Flutter SDK](https://docs.flutter.dev/get-started/install) (stable channel).

```bash
git clone <this repo>
cd food_scanner
./scripts/bootstrap.sh   # first time only: generates android/ and ios/
flutter run
```

## Data

Product data from [Open Food Facts](https://world.openfoodfacts.org), available under the [Open Database License](https://opendatacommons.org/licenses/odbl/1-0/). Scores and grades are this project's own analysis, not official ratings.

## License

Code: [MIT](LICENSE).
